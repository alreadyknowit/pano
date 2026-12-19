import SwiftUI
import AppKit

struct HistoryView: View {
    @ObservedObject var model: PopupModel
    @ObservedObject var store: HistoryStore
    @FocusState private var searchFocused: Bool

    var body: some View {
        let items = model.visibleItems
        VStack(spacing: 0) {
            header
            searchField
                .padding(.horizontal, 12)
                .padding(.bottom, 8)
            Picker("", selection: $model.filter) {
                ForEach(KindFilter.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .padding(.horizontal, 12)
            .padding(.bottom, 10)

            Divider().opacity(0.6)

            if items.isEmpty {
                emptyState
            } else {
                list(items)
            }

            Divider().opacity(0.6)
            footer
        }
        .frame(width: PopupController.panelSize.width, height: PopupController.panelSize.height)
        .onChange(of: model.focusToken) { _ in searchFocused = true }
    }

    // MARK: - Parçalar

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            Image(systemName: "doc.on.clipboard")
                .foregroundStyle(.secondary)
            Text("Pano")
                .font(.system(size: 15, weight: .semibold))
            Spacer()
            if store.items.contains(where: { !$0.pinned }) {
                Button("Tümünü temizle") { store.clearUnpinned() }
                    .buttonStyle(.borderless)
                    .font(.system(size: 12))
                    .help("Sabitlenmiş öğeler korunur")
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 14)
        .padding(.bottom, 10)
    }

    private var searchField: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
                .font(.system(size: 12))
            TextField("Ara", text: $model.query)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .focused($searchFocused)
            if !model.query.isEmpty {
                Button { model.query = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(Color.primary.opacity(0.06))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5)
        )
    }

    private func list(_ items: [ClipItem]) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 8) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        ClipCard(item: item,
                                 index: index,
                                 isSelected: index == model.selectedIndex,
                                 store: store,
                                 onPaste: { model.paste(item) },
                                 onTogglePin: { store.togglePin(item.id) },
                                 onDelete: { store.remove(item.id) })
                            .id(item.id)
                    }
                }
                .padding(10)
            }
            .onChange(of: model.selectedIndex) { newIndex in
                guard items.indices.contains(newIndex) else { return }
                withAnimation(.easeOut(duration: 0.12)) {
                    proxy.scrollTo(items[newIndex].id)
                }
            }
            .onChange(of: model.focusToken) { _ in
                if let first = items.first { proxy.scrollTo(first.id, anchor: .top) }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Spacer()
            Image(systemName: model.query.isEmpty ? "doc.on.clipboard" : "magnifyingglass")
                .font(.system(size: 34, weight: .light))
                .foregroundStyle(.tertiary)
            Text(model.query.isEmpty ? "Henüz bir şey kopyalanmadı" : "Sonuç bulunamadı")
                .font(.system(size: 13, weight: .medium))
            Text(model.query.isEmpty
                 ? "Kopyaladığın metin ve görseller burada görünür."
                 : "Farklı bir arama dene.")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
    }

    private var footer: some View {
        HStack(spacing: 10) {
            hint("↑↓", "gez")
            hint("↩", "yapıştır")
            hint("⌘P", "sabitle")
            hint("⌘⌫", "sil")
            Spacer()
            hint("esc", "kapat")
        }
        .font(.system(size: 11))
        .foregroundStyle(.secondary)
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }

    private func hint(_ key: String, _ label: String) -> some View {
        HStack(spacing: 3) {
            Text(key)
                .font(.system(size: 10, weight: .medium, design: .rounded))
                .padding(.horizontal, 4)
                .padding(.vertical, 1)
                .background(RoundedRectangle(cornerRadius: 3).fill(Color.primary.opacity(0.08)))
            Text(label)
        }
    }
}

// MARK: - Kart

struct ClipCard: View {
    let item: ClipItem
    let index: Int
    let isSelected: Bool
    let store: HistoryStore
    let onPaste: () -> Void
    let onTogglePin: () -> Void
    let onDelete: () -> Void

    @State private var hovering = false

    private static let relativeFormatter: RelativeDateTimeFormatter = {
        let f = RelativeDateTimeFormatter()
        f.locale = Locale(identifier: "tr_TR")
        f.unitsStyle = .short
        return f
    }()

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            preview
            metaRow
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(background)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(isSelected ? Color.accentColor : Color.primary.opacity(0.08),
                              lineWidth: isSelected ? 1.5 : 0.5)
        )
        .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .onTapGesture(perform: onPaste)
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.1), value: isSelected)
    }

    private var background: Color {
        if isSelected { return Color.accentColor.opacity(0.18) }
        if hovering { return Color.primary.opacity(0.09) }
        return Color.primary.opacity(0.045)
    }

    @ViewBuilder
    private var preview: some View {
        switch item.kind {
        case .text:
            Text(previewText)
                .font(.system(size: 13))
                .lineLimit(4)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
        case .image:
            if let url = store.imageURL(for: item), let image = ImageCache.shared.image(at: url) {
                Image(nsImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(maxWidth: .infinity, maxHeight: 130, alignment: .leading)
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .strokeBorder(Color.primary.opacity(0.1), lineWidth: 0.5)
                    )
            } else {
                Label("Görsel", systemImage: "photo")
                    .foregroundStyle(.secondary)
            }
        case .file:
            VStack(alignment: .leading, spacing: 4) {
                ForEach(Array(item.fileURLs.prefix(3).enumerated()), id: \.offset) { _, url in
                    HStack(spacing: 6) {
                        Image(nsImage: ImageCache.shared.appIcon(path: url.path))
                            .resizable()
                            .frame(width: 18, height: 18)
                        Text(url.lastPathComponent)
                            .font(.system(size: 13))
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }
                if item.fileURLs.count > 3 {
                    Text("+\(item.fileURLs.count - 3) dosya daha")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var previewText: String {
        let text = item.text ?? ""
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return String(trimmed.prefix(600))
    }

    private var metaRow: some View {
        HStack(spacing: 6) {
            if let path = item.sourceAppPath {
                Image(nsImage: ImageCache.shared.appIcon(path: path))
                    .resizable()
                    .frame(width: 14, height: 14)
            }
            Text(metaText)
                .lineLimit(1)
            Spacer(minLength: 4)

            if hovering || isSelected || item.pinned {
                Button(action: onTogglePin) {
                    Image(systemName: item.pinned ? "pin.fill" : "pin")
                        .rotationEffect(.degrees(45))
                }
                .buttonStyle(.plain)
                .foregroundStyle(item.pinned ? Color.accentColor : Color.secondary)
                .help(item.pinned ? "Sabitlemeyi kaldır" : "Sabitle")
            }
            if hovering || isSelected {
                Button(action: onDelete) {
                    Image(systemName: "trash")
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .help("Sil")
            }
            if index < 9 {
                Text("⌘\(index + 1)")
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundStyle(.tertiary)
            }
        }
        .font(.system(size: 11))
        .foregroundStyle(.secondary)
    }

    private var metaText: String {
        var parts: [String] = []
        if let app = item.sourceAppName { parts.append(app) }
        switch item.kind {
        case .image:
            if let w = item.imageWidth, let h = item.imageHeight { parts.append("\(Int(w))×\(Int(h))") }
        case .text:
            let count = item.text?.count ?? 0
            parts.append("\(count) karakter")
        case .file:
            break
        }
        parts.append(Self.relativeFormatter.localizedString(for: item.date, relativeTo: Date()))
        return parts.joined(separator: " · ")
    }
}
