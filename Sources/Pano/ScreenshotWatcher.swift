import AppKit

/// macOS'ta alınan ekran görüntülerini (⌘⇧3 / ⌘⇧4 / ⌘⇧5 — dosyaya kaydedilenler) algılar,
/// pano geçmişine ekler ve sistem panosuna da koyar (Windows'taki gibi, ayrıca "panoya kaydet" gerekmez).
/// İki yöntem birlikte çalışır:
///  1) Ekran görüntüsü klasörünün doğrudan izlenmesi (DispatchSource) — hızlı ve güvenilir.
///  2) Spotlight (kMDItemIsScreenCapture) — klasör değiştirilmişse ya da 1) kaçırırsa yedek.
final class ScreenshotWatcher {
    private static let defaultsKey = "captureScreenshots"
    private static let screenshotAppPath = "/System/Applications/Utilities/Screenshot.app"
    private static let imageExtensions: Set<String> = ["png", "jpg", "jpeg", "heic", "tiff", "tif", "gif", "bmp"]
    private static let namePrefixes = ["Ekran Resmi", "Ekran Görüntüsü", "Screenshot", "Screen Shot", "Bildschirmfoto", "Capture d’écran"]

    private let store: HistoryStore
    /// Görüntü panoya yazıldıktan sonra çağrılır (ClipboardMonitor'un tekrar eklememesi için).
    var onWroteToPasteboard: () -> Void = {}

    private var startDate = Date()
    private var seen = Set<String>()
    private var query: NSMetadataQuery?
    private var observers: [NSObjectProtocol] = []
    private var folderSources: [DispatchSourceFileSystemObject] = []
    private var watchedFolders: [URL] = []
    private var scanWorkItem: DispatchWorkItem?

    var isEnabled: Bool {
        get { UserDefaults.standard.object(forKey: Self.defaultsKey) as? Bool ?? true }
        set {
            UserDefaults.standard.set(newValue, forKey: Self.defaultsKey)
            newValue ? start() : stop()
        }
    }

    init(store: HistoryStore) {
        self.store = store
    }

    func startIfEnabled() {
        if isEnabled { start() }
    }

    func start() {
        stop()
        startDate = Date()
        startFolderWatchers()
        startSpotlightQuery()
    }

    func stop() {
        folderSources.forEach { $0.cancel() }
        folderSources.removeAll()
        watchedFolders.removeAll()
        query?.stop()
        query = nil
        observers.forEach(NotificationCenter.default.removeObserver)
        observers.removeAll()
    }

    // MARK: - Klasör izleme

    /// `defaults write com.apple.screencapture location …` ile ayarlanan klasör, yoksa Masaüstü.
    static func screenshotFolder() -> URL {
        let home = FileManager.default.homeDirectoryForCurrentUser
        if let raw = UserDefaults(suiteName: "com.apple.screencapture")?.string(forKey: "location"), !raw.isEmpty {
            let path = (raw as NSString).expandingTildeInPath
            var isDir: ObjCBool = false
            if FileManager.default.fileExists(atPath: path, isDirectory: &isDir), isDir.boolValue {
                return URL(fileURLWithPath: path, isDirectory: true)
            }
        }
        return home.appendingPathComponent("Desktop", isDirectory: true)
    }

    private func startFolderWatchers() {
        var folders = [Self.screenshotFolder()]
        let desktop = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Desktop", isDirectory: true)
        if !folders.contains(desktop) { folders.append(desktop) }

        for folder in folders {
            let fd = open(folder.path, O_EVTONLY)
            guard fd >= 0 else {
                NSLog("Pano: ekran görüntüsü klasörü izlenemiyor (\(folder.path)), errno \(errno) — Spotlight kullanılacak")
                continue
            }
            let source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: fd, eventMask: [.write, .rename], queue: .main)
            source.setEventHandler { [weak self] in self?.scheduleScan() }
            source.setCancelHandler { close(fd) }
            source.resume()
            folderSources.append(source)
            watchedFolders.append(folder)
        }
        // Var olan dosyaları "görüldü" say.
        for folder in watchedFolders {
            for url in contents(of: folder) { seen.insert(url.path) }
        }
    }

    private func scheduleScan() {
        scanWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.scanFolders() }
        scanWorkItem = work
        // macOS önce gizli ".Ekran Resmi…" dosyası yazar, sonra yeniden adlandırır; biraz bekle.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: work)
    }

    private func contents(of folder: URL) -> [URL] {
        (try? FileManager.default.contentsOfDirectory(
            at: folder,
            includingPropertiesForKeys: [.creationDateKey],
            options: [.skipsHiddenFiles, .skipsSubdirectoryDescendants])) ?? []
    }

    private func scanFolders() {
        for folder in watchedFolders {
            for url in contents(of: folder) where !seen.contains(url.path) {
                guard Self.imageExtensions.contains(url.pathExtension.lowercased()) else { continue }
                let created = (try? url.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? .distantPast
                guard created >= startDate.addingTimeInterval(-2) else { seen.insert(url.path); continue }
                guard Self.isScreenshot(url) else { continue }
                seen.insert(url.path)
                importScreenshot(at: url)
            }
        }
    }

    private static func isScreenshot(_ url: URL) -> Bool {
        let attr = "com.apple.metadata:kMDItemIsScreenCapture"
        if getxattr(url.path, attr, nil, 0, 0, 0) > 0 { return true }
        let name = url.lastPathComponent
        return namePrefixes.contains { name.hasPrefix($0) }
    }

    // MARK: - Spotlight (yedek)

    private func startSpotlightQuery() {
        let query = NSMetadataQuery()
        query.predicate = NSPredicate(format: "%K == 1 AND %K >= %@",
                                      "kMDItemIsScreenCapture", NSMetadataItemFSCreationDateKey,
                                      startDate.addingTimeInterval(-2) as NSDate)
        query.searchScopes = [NSMetadataQueryLocalComputerScope]
        query.notificationBatchingInterval = 0.3

        let center = NotificationCenter.default
        let handler: (Notification) -> Void = { [weak self] _ in self?.processQueryResults() }
        observers.append(center.addObserver(forName: .NSMetadataQueryDidFinishGathering, object: query, queue: .main, using: handler))
        observers.append(center.addObserver(forName: .NSMetadataQueryDidUpdate, object: query, queue: .main, using: handler))
        self.query = query
        if !query.start() { NSLog("Pano: Spotlight sorgusu başlatılamadı") }
    }

    private func processQueryResults() {
        guard let query else { return }
        query.disableUpdates()
        defer { query.enableUpdates() }
        for case let item as NSMetadataItem in query.results {
            guard let path = item.value(forAttribute: NSMetadataItemPathKey) as? String,
                  !seen.contains(path) else { continue }
            seen.insert(path)
            importScreenshot(at: URL(fileURLWithPath: path))
        }
    }

    // MARK: - İçe aktarma

    private func importScreenshot(at url: URL, attempt: Int = 0, lastSize: Int = -1) {
        let size = (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int) ?? 0
        // Dosya hâlâ yazılıyorsa boyut sabitlenene kadar bekle.
        guard size > 0, size == lastSize,
              let data = try? Data(contentsOf: url), let rep = NSBitmapImageRep(data: data) else {
            if attempt < 12 {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                    self.importScreenshot(at: url, attempt: attempt + 1, lastSize: size)
                }
            } else {
                NSLog("Pano: ekran görüntüsü okunamadı: \(url.path)")
            }
            return
        }
        let png: Data
        if url.pathExtension.lowercased() == "png" {
            png = data
        } else if let converted = rep.representation(using: .png, properties: [:]) {
            png = converted
        } else {
            return
        }
        store.addImage(png: png,
                       size: CGSize(width: rep.pixelsWide, height: rep.pixelsHigh),
                       source: nil,
                       sourceName: "Ekran Görüntüsü",
                       sourcePath: FileManager.default.fileExists(atPath: Self.screenshotAppPath) ? Self.screenshotAppPath : nil)

        // Sistem panosuna da koy: normal yapıştırma bu görüntüyü kullanır.
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setData(png, forType: .png)
        if let tiff = rep.tiffRepresentation { pb.setData(tiff, forType: .tiff) }
        onWroteToPasteboard()
    }
}
