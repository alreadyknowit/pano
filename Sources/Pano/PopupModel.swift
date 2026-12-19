import Foundation
import Combine

enum KindFilter: String, CaseIterable, Identifiable {
    case all = "Tümü"
    case text = "Metin"
    case image = "Görsel"
    case file = "Dosya"

    var id: String { rawValue }

    func matches(_ kind: ClipKind) -> Bool {
        switch self {
        case .all: return true
        case .text: return kind == .text
        case .image: return kind == .image
        case .file: return kind == .file
        }
    }
}

final class PopupModel: ObservableObject {
    let store: HistoryStore

    @Published var query = "" {
        didSet { if oldValue != query { selectedIndex = 0 } }
    }
    @Published var filter: KindFilter = .all {
        didSet { if oldValue != filter { selectedIndex = 0 } }
    }
    @Published var selectedIndex = 0
    /// Arttıkça arama kutusuna odaklanılır.
    @Published var focusToken = 0
    @Published var shortcutTitle = "⌘V"

    var onPaste: (ClipItem) -> Void = { _ in }
    var onClose: () -> Void = {}

    private var cancellable: AnyCancellable?

    init(store: HistoryStore) {
        self.store = store
        // Öğe silinince seçimi sınırlar içinde tut.
        cancellable = store.$items.sink { [weak self] _ in
            DispatchQueue.main.async { self?.clampSelection() }
        }
    }

    var visibleItems: [ClipItem] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return store.items.filter { item in
            guard filter.matches(item.kind) else { return false }
            guard !q.isEmpty else { return true }
            if let text = item.text, text.localizedCaseInsensitiveContains(q) { return true }
            if let app = item.sourceAppName, app.localizedCaseInsensitiveContains(q) { return true }
            return false
        }
    }

    var selectedItem: ClipItem? {
        let items = visibleItems
        return items.indices.contains(selectedIndex) ? items[selectedIndex] : nil
    }

    func reset() {
        query = ""
        filter = .all
        selectedIndex = 0
        focusToken += 1
    }

    func moveSelection(_ delta: Int) {
        let count = visibleItems.count
        guard count > 0 else { selectedIndex = 0; return }
        selectedIndex = max(0, min(count - 1, selectedIndex + delta))
    }

    func selectLast() { selectedIndex = max(0, visibleItems.count - 1) }
    func selectFirst() { selectedIndex = 0 }

    func cycleFilter(backwards: Bool = false) {
        let all = KindFilter.allCases
        let idx = all.firstIndex(of: filter) ?? 0
        let next = (idx + (backwards ? all.count - 1 : 1)) % all.count
        filter = all[next]
    }

    func paste(_ item: ClipItem) { onPaste(item) }

    func pasteSelected() {
        if let item = selectedItem { onPaste(item) }
    }

    func paste(at index: Int) {
        let items = visibleItems
        guard items.indices.contains(index) else { return }
        onPaste(items[index])
    }

    func deleteSelected() {
        if let item = selectedItem { store.remove(item.id) }
    }

    func togglePinSelected() {
        if let item = selectedItem { store.togglePin(item.id) }
    }

    private func clampSelection() {
        let count = visibleItems.count
        if selectedIndex >= count { selectedIndex = max(0, count - 1) }
    }
}
