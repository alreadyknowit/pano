import AppKit
import SwiftUI

/// Odağı önündeki uygulamadan çalmayan, ama klavye girdisi alabilen panel.
final class PopupPanel: NSPanel {
    init(size: NSSize) {
        super.init(contentRect: NSRect(origin: .zero, size: size),
                   styleMask: [.nonactivatingPanel, .titled, .fullSizeContentView],
                   backing: .buffered,
                   defer: true)
        isFloatingPanel = true
        level = .popUpMenu
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        isMovableByWindowBackground = true
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        animationBehavior = .utilityWindow
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        for button in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
            standardWindowButton(button)?.isHidden = true
        }
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

final class PopupController: NSObject, NSWindowDelegate {
    static let panelSize = NSSize(width: 380, height: 520)

    let model: PopupModel
    private let panel: PopupPanel
    private var keyMonitor: Any?
    /// Pano açılmadan önce öndeki uygulama — yapıştırma buraya yapılır.
    private(set) var previousApp: NSRunningApplication?

    var onPaste: (ClipItem) -> Void = { _ in } {
        didSet { model.onPaste = onPaste }
    }

    var isVisible: Bool { panel.isVisible }

    init(store: HistoryStore) {
        model = PopupModel(store: store)
        panel = PopupPanel(size: Self.panelSize)
        super.init()

        let effect = NSVisualEffectView(frame: NSRect(origin: .zero, size: Self.panelSize))
        effect.material = .popover
        effect.blendingMode = .behindWindow
        effect.state = .active
        effect.autoresizingMask = [.width, .height]

        let hosting = NSHostingView(rootView: HistoryView(model: model, store: store))
        hosting.frame = effect.bounds
        hosting.autoresizingMask = [.width, .height]
        effect.addSubview(hosting)

        panel.contentView = effect
        panel.delegate = self
        model.onClose = { [weak self] in self?.hide() }
    }

    func toggle() {
        isVisible ? hide() : show()
    }

    func show() {
        let front = NSWorkspace.shared.frontmostApplication
        if front?.processIdentifier != NSRunningApplication.current.processIdentifier {
            previousApp = front
        }
        model.reset()
        positionPanel()
        panel.alphaValue = 1
        panel.makeKeyAndOrderFront(nil)
        installKeyMonitor()
        DispatchQueue.main.async { self.model.focusToken += 1 }
    }

    func hide() {
        removeKeyMonitor()
        panel.orderOut(nil)
    }

    func pasteSelected() { model.pasteSelected() }

    func windowDidResignKey(_ notification: Notification) {
        hide()
    }

    // MARK: - Konumlandırma (Windows'taki gibi imlecin yanında)

    private func positionPanel() {
        let size = panel.frame.size
        let caret = Paster.isTrusted ? Paster.caretRect() : nil
        let anchor: NSPoint
        if let caret {
            anchor = NSPoint(x: caret.minX, y: caret.minY - 6)
        } else {
            let mouse = NSEvent.mouseLocation
            anchor = NSPoint(x: mouse.x + 4, y: mouse.y - 4)
        }

        let screen = NSScreen.screens.first(where: { NSMouseInRect(anchor, $0.frame, false) })
            ?? NSScreen.main ?? NSScreen.screens.first
        guard let visible = screen?.visibleFrame else { return }

        var origin = NSPoint(x: anchor.x, y: anchor.y - size.height)
        // Altta yer yoksa imlecin üstüne aç.
        if origin.y < visible.minY {
            if let caret { origin.y = caret.maxY + 6 } else { origin.y = anchor.y + 8 }
        }
        origin.x = min(max(origin.x, visible.minX + 8), visible.maxX - size.width - 8)
        origin.y = min(max(origin.y, visible.minY + 8), visible.maxY - size.height - 8)
        panel.setFrameOrigin(origin)
    }

    // MARK: - Klavye

    private func installKeyMonitor() {
        removeKeyMonitor()
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, self.panel.isKeyWindow else { return event }
            return self.handleKey(event) ? nil : event
        }
    }

    private func removeKeyMonitor() {
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        keyMonitor = nil
    }

    /// true dönerse olay tüketilir.
    private func handleKey(_ event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        let cmd = flags.contains(.command)
        switch Int(event.keyCode) {
        case 125: model.moveSelection(1); return true           // ↓
        case 126: model.moveSelection(-1); return true          // ↑
        case 121: model.moveSelection(5); return true           // Page Down
        case 116: model.moveSelection(-5); return true          // Page Up
        case 115: model.selectFirst(); return true              // Home
        case 119: model.selectLast(); return true               // End
        case 36, 76: model.pasteSelected(); return true         // Return / Enter
        case 53: hide(); return true                             // Esc
        case 48: model.cycleFilter(backwards: flags.contains(.shift)); return true // Tab
        case 51 where cmd, 117: model.deleteSelected(); return true // ⌘⌫ / Del
        case 35 where cmd: model.togglePinSelected(); return true   // ⌘P
        case 9 where cmd: model.pasteSelected(); return true        // ⌘V (panel açıkken)
        default:
            break
        }
        // ⌘1 … ⌘9 hızlı yapıştırma
        if cmd, let chars = event.charactersIgnoringModifiers, let n = Int(chars), (1...9).contains(n) {
            model.paste(at: n - 1)
            return true
        }
        return false
    }
}
