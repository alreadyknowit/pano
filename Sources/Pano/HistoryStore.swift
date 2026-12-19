import AppKit
import CryptoKit

/// Pano geçmişini tutar ve diske kaydeder (~/Library/Application Support/Pano).
final class HistoryStore: ObservableObject {
    @Published private(set) var items: [ClipItem] = []

    /// Windows'taki gibi sabitlenmemiş en son 25 öğe tutulur.
    let maxUnpinned = 25

    private let baseURL: URL
    private let imagesURL: URL
    private let indexURL: URL
    private var saveWorkItem: DispatchWorkItem?

    init() {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        baseURL = support.appendingPathComponent("Pano", isDirectory: true)
        imagesURL = baseURL.appendingPathComponent("Images", isDirectory: true)
        indexURL = baseURL.appendingPathComponent("history.json")
        try? FileManager.default.createDirectory(at: imagesURL, withIntermediateDirectories: true)
        load()
    }

    // MARK: - Ekleme

    func addText(_ text: String, rtf: Data?, source: NSRunningApplication?) {
        let hash = Self.hash(Data(("t:" + text).utf8))
        // Çok büyük RTF verisini saklama.
        let rtfToKeep = (rtf?.count ?? 0) < 2_000_000 ? rtf : nil
        let item = ClipItem(kind: .text, text: text, rtf: rtfToKeep, contentHash: hash, date: Date(),
                            sourceAppName: source?.localizedName, sourceAppPath: source?.bundleURL?.path)
        insert(item)
    }

    func addFiles(_ urls: [URL], source: NSRunningApplication?) {
        let joined = urls.map(\.path).joined(separator: "\n")
        let hash = Self.hash(Data(("f:" + joined).utf8))
        let item = ClipItem(kind: .file, text: joined, contentHash: hash, date: Date(),
                            sourceAppName: source?.localizedName, sourceAppPath: source?.bundleURL?.path)
        insert(item)
    }

    func addImage(png: Data, size: CGSize, source: NSRunningApplication?,
                  sourceName: String? = nil, sourcePath: String? = nil) {
        let hash = Self.hash(png)
        if bumpExisting(hash: hash, source: source) { return }
        var item = ClipItem(kind: .image, contentHash: hash, date: Date(),
                            sourceAppName: sourceName ?? source?.localizedName,
                            sourceAppPath: sourcePath ?? source?.bundleURL?.path)
        let fileName = item.id.uuidString + ".png"
        do {
            try png.write(to: imagesURL.appendingPathComponent(fileName), options: .atomic)
        } catch {
            NSLog("Pano: görsel kaydedilemedi: \(error)")
            return
        }
        item.imageFile = fileName
        item.imageWidth = Double(size.width)
        item.imageHeight = Double(size.height)
        insert(item)
    }

    private func insert(_ item: ClipItem) {
        if bumpExisting(hash: item.contentHash, source: nil, date: item.date) { return }
        items.insert(item, at: 0)
        trim()
        scheduleSave()
    }

    /// Aynı içerik zaten varsa en üste taşır.
    @discardableResult
    private func bumpExisting(hash: String, source: NSRunningApplication?, date: Date = Date()) -> Bool {
        guard let idx = items.firstIndex(where: { $0.contentHash == hash }) else { return false }
        var existing = items.remove(at: idx)
        existing.date = date
        if let source {
            existing.sourceAppName = source.localizedName
            existing.sourceAppPath = source.bundleURL?.path
        }
        items.insert(existing, at: 0)
        scheduleSave()
        return true
    }

    // MARK: - Düzenleme

    func moveToTop(_ id: UUID) {
        guard let idx = items.firstIndex(where: { $0.id == id }), idx != 0 else { return }
        var item = items.remove(at: idx)
        item.date = Date()
        items.insert(item, at: 0)
        scheduleSave()
    }

    func togglePin(_ id: UUID) {
        guard let idx = items.firstIndex(where: { $0.id == id }) else { return }
        items[idx].pinned.toggle()
        trim()
        scheduleSave()
    }

    func remove(_ id: UUID) {
        guard let idx = items.firstIndex(where: { $0.id == id }) else { return }
        let item = items.remove(at: idx)
        deleteFiles(of: item)
        scheduleSave()
    }

    /// Windows'taki "Tümünü temizle" gibi: sabitlenmiş öğeler kalır.
    func clearUnpinned() {
        let removed = items.filter { !$0.pinned }
        items.removeAll { !$0.pinned }
        removed.forEach(deleteFiles)
        scheduleSave()
    }

    private func trim() {
        var unpinnedCount = 0
        var kept: [ClipItem] = []
        for item in items {
            if item.pinned {
                kept.append(item)
            } else if unpinnedCount < maxUnpinned {
                unpinnedCount += 1
                kept.append(item)
            } else {
                deleteFiles(of: item)
            }
        }
        items = kept
    }

    // MARK: - Görseller

    func imageURL(for item: ClipItem) -> URL? {
        guard let file = item.imageFile else { return nil }
        return imagesURL.appendingPathComponent(file)
    }

    func imageData(for item: ClipItem) -> Data? {
        guard let url = imageURL(for: item) else { return nil }
        return try? Data(contentsOf: url)
    }

    private func deleteFiles(of item: ClipItem) {
        if let url = imageURL(for: item) {
            try? FileManager.default.removeItem(at: url)
            ImageCache.shared.remove(url)
        }
    }

    // MARK: - Kalıcılık

    private func load() {
        guard let data = try? Data(contentsOf: indexURL) else { return }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let loaded = try? decoder.decode([ClipItem].self, from: data) {
            // Görsel dosyası kaybolmuş öğeleri at.
            items = loaded.filter { item in
                guard item.kind == .image else { return true }
                guard let url = imageURL(for: item) else { return false }
                return FileManager.default.fileExists(atPath: url.path)
            }
        }
    }

    private func scheduleSave() {
        saveWorkItem?.cancel()
        let snapshot = items
        let url = indexURL
        let work = DispatchWorkItem {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            if let data = try? encoder.encode(snapshot) {
                try? data.write(to: url, options: .atomic)
            }
        }
        saveWorkItem = work
        DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 0.5, execute: work)
    }

    static func hash(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}

/// Küçük resimler ve uygulama simgeleri için bellek önbelleği.
final class ImageCache {
    static let shared = ImageCache()
    private let cache = NSCache<NSURL, NSImage>()
    private let iconCache = NSCache<NSString, NSImage>()

    func image(at url: URL) -> NSImage? {
        if let cached = cache.object(forKey: url as NSURL) { return cached }
        guard let image = NSImage(contentsOf: url) else { return nil }
        cache.setObject(image, forKey: url as NSURL)
        return image
    }

    func remove(_ url: URL) {
        cache.removeObject(forKey: url as NSURL)
    }

    func appIcon(path: String) -> NSImage {
        if let cached = iconCache.object(forKey: path as NSString) { return cached }
        let icon = NSWorkspace.shared.icon(forFile: path)
        iconCache.setObject(icon, forKey: path as NSString)
        return icon
    }
}
