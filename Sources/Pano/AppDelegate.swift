import AppKit
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let store = HistoryStore()
    private var monitor: ClipboardMonitor!
    private var popup: PopupController!
    private var hotkeys: HotkeyManager!
    private var screenshots: ScreenshotWatcher!
    private var statusItem: NSStatusItem!

    func applicationDidFinishLaunching(_ notification: Notification) {
        monitor = ClipboardMonitor(store: store)
        monitor.start()

        screenshots = ScreenshotWatcher(store: store)
        screenshots.onWroteToPasteboard = { [weak self] in self?.monitor.syncChangeCount() }
        screenshots.startIfEnabled()

        popup = PopupController(store: store)
        popup.onPaste = { [weak self] item in self?.paste(item) }

        hotkeys = HotkeyManager()
        hotkeys.isPopupOpen = { [weak self] in self?.popup.isVisible ?? false }
        hotkeys.onTrigger = { [weak self] in self?.togglePopup() }
        hotkeys.onRepeatWhileOpen = { [weak self] in self?.popup.pasteSelected() }

        // Yapıştırma ve ⌘V için Erişilebilirlik izni gerekir; ilk açılışta sor.
        if !Paster.isTrusted { Paster.requestAccessibility(prompt: true) }
        hotkeys.start()

        setupStatusItem()
    }

    private func togglePopup() {
        popup.model.shortcutTitle = hotkeys.activeShortcutTitle
        popup.toggle()
    }

    private func paste(_ item: ClipItem) {
        Paster.write(item, store: store)
        monitor.syncChangeCount()
        store.moveToTop(item.id)

        let target = popup.previousApp
        popup.hide()

        guard Paster.isTrusted else {
            // İzin yoksa öğe yine de panoya kopyalanmış olur; kullanıcı ⌘V ile yapıştırabilir.
            Paster.requestAccessibility(prompt: true)
            return
        }
        if let target, !target.isActive {
            target.activate(options: [])
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
            Paster.sendPasteKeystroke()
        }
    }

    // MARK: - Menü çubuğu

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "doc.on.clipboard", accessibilityDescription: "Pano")
            button.image?.isTemplate = true
        }
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        let show = NSMenuItem(title: "Pano Geçmişini Göster  (\(hotkeys.activeShortcutTitle))",
                              action: #selector(showPopupFromMenu), keyEquivalent: "")
        show.target = self
        menu.addItem(show)
        menu.addItem(.separator())

        let shortcutItem = NSMenuItem(title: "Kısayol", action: nil, keyEquivalent: "")
        let shortcutMenu = NSMenu()
        for mode in HotkeyManager.Mode.allCases {
            let item = NSMenuItem(title: mode.title, action: #selector(selectMode(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = mode.rawValue
            item.state = hotkeys.mode == mode ? .on : .off
            shortcutMenu.addItem(item)
        }
        if hotkeys.usingFallback {
            shortcutMenu.addItem(.separator())
            let note = NSMenuItem(title: "⌘V için Erişilebilirlik izni gerekli — şimdilik ⌘⇧V", action: nil, keyEquivalent: "")
            note.isEnabled = false
            shortcutMenu.addItem(note)
        }
        shortcutItem.submenu = shortcutMenu
        menu.addItem(shortcutItem)

        let shots = NSMenuItem(title: "Ekran Görüntülerini Ekle", action: #selector(toggleScreenshots), keyEquivalent: "")
        shots.target = self
        shots.state = screenshots.isEnabled ? .on : .off
        menu.addItem(shots)

        let login = NSMenuItem(title: "Girişte Başlat", action: #selector(toggleLaunchAtLogin), keyEquivalent: "")
        login.target = self
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        menu.addItem(login)

        if !Paster.isTrusted {
            let ax = NSMenuItem(title: "Erişilebilirlik İzni Ver…", action: #selector(openAccessibility), keyEquivalent: "")
            ax.target = self
            menu.addItem(ax)
        }

        menu.addItem(.separator())
        let clear = NSMenuItem(title: "Geçmişi Temizle", action: #selector(clearHistory), keyEquivalent: "")
        clear.target = self
        menu.addItem(clear)

        menu.addItem(.separator())
        let quit = NSMenuItem(title: "Pano'dan Çık", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        menu.addItem(quit)
    }

    @objc private func showPopupFromMenu() {
        // Menü kapandıktan sonra aç ki odak doğru uygulamada kalsın.
        DispatchQueue.main.async { self.togglePopup() }
    }

    @objc private func selectMode(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let mode = HotkeyManager.Mode(rawValue: raw) else { return }
        if mode == .commandV && !Paster.isTrusted { Paster.requestAccessibility(prompt: true) }
        hotkeys.mode = mode
    }

    @objc private func toggleLaunchAtLogin() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            NSLog("Pano: girişte başlatma ayarlanamadı: \(error)")
        }
    }

    @objc private func toggleScreenshots() {
        screenshots.isEnabled.toggle()
    }

    @objc private func openAccessibility() {
        Paster.requestAccessibility(prompt: true)
        Paster.openAccessibilitySettings()
    }

    @objc private func clearHistory() {
        store.clearUnpinned()
    }
}
