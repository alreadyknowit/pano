import Foundation

enum ClipKind: String, Codable {
    case text
    case image
    case file
}

struct ClipItem: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var kind: ClipKind
    /// Metin içeriği; dosyalar için satır satır dosya yolları.
    var text: String?
    /// Biçimlendirilmiş metin (varsa) — yapıştırırken biçim korunur.
    var rtf: Data?
    /// Görseller için Images klasöründeki PNG dosya adı.
    var imageFile: String?
    var imageWidth: Double?
    var imageHeight: Double?
    /// Yinelenenleri ayıklamak için içerik özeti.
    var contentHash: String
    var date: Date
    var pinned: Bool = false
    var sourceAppName: String?
    var sourceAppPath: String?

    var fileURLs: [URL] {
        guard kind == .file, let text else { return [] }
        return text.split(separator: "\n").map { URL(fileURLWithPath: String($0)) }
    }
}
