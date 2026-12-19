import AppKit
import ApplicationServices

enum Paster {
    /// Seçilen öğeyi sistem panosuna yazar.
    static func write(_ item: ClipItem, store: HistoryStore) {
        let pb = NSPasteboard.general
        pb.clearContents()
        switch item.kind {
        case .text:
            if let text = item.text { pb.setString(text, forType: .string) }
            if let rtf = item.rtf { pb.setData(rtf, forType: .rtf) }
        case .image:
            if let png = store.imageData(for: item) {
                pb.setData(png, forType: .png)
                if let tiff = NSImage(data: png)?.tiffRepresentation {
                    pb.setData(tiff, forType: .tiff)
                }
            }
        case .file:
            pb.writeObjects(item.fileURLs as [NSURL])
        }
    }

    /// Önündeki uygulamaya ⌘V gönderir (Erişilebilirlik izni gerekir).
    static func sendPasteKeystroke() {
        let source = CGEventSource(stateID: .combinedSessionState)
        let vKey: CGKeyCode = 9
        guard let down = CGEvent(keyboardEventSource: source, virtualKey: vKey, keyDown: true),
              let up = CGEvent(keyboardEventSource: source, virtualKey: vKey, keyDown: false) else { return }
        down.flags = .maskCommand
        up.flags = .maskCommand
        // Kendi ⌘V dinleyicimizin bu tuşu yakalamaması için işaretle.
        down.setIntegerValueField(.eventSourceUserData, value: HotkeyManager.syntheticMarker)
        up.setIntegerValueField(.eventSourceUserData, value: HotkeyManager.syntheticMarker)
        down.post(tap: .cghidEventTap)
        up.post(tap: .cghidEventTap)
    }

    static var isTrusted: Bool { AXIsProcessTrusted() }

    static func requestAccessibility(prompt: Bool) {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([key: prompt] as CFDictionary)
    }

    static func openAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    /// Odaklanmış metin alanındaki imlecin ekran konumu (Cocoa koordinatları).
    static func caretRect() -> CGRect? {
        let system = AXUIElementCreateSystemWide()
        var focusedRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(system, kAXFocusedUIElementAttribute as CFString, &focusedRef) == .success,
              let focusedRef, CFGetTypeID(focusedRef) == AXUIElementGetTypeID() else { return nil }
        let element = focusedRef as! AXUIElement

        var rangeRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXSelectedTextRangeAttribute as CFString, &rangeRef) == .success,
              let rangeRef else { return nil }

        var boundsRef: CFTypeRef?
        guard AXUIElementCopyParameterizedAttributeValue(element, kAXBoundsForRangeParameterizedAttribute as CFString,
                                                         rangeRef, &boundsRef) == .success,
              let boundsRef, CFGetTypeID(boundsRef) == AXValueGetTypeID() else { return nil }

        var rect = CGRect.zero
        guard AXValueGetValue(boundsRef as! AXValue, .cgRect, &rect) else { return nil }
        if rect.origin == .zero && rect.size == .zero { return nil }

        // AX koordinatları sol üstten başlar; Cocoa sol alttan.
        guard let primary = NSScreen.screens.first else { return nil }
        let flippedY = primary.frame.height - rect.maxY
        return CGRect(x: rect.minX, y: flippedY, width: max(rect.width, 1), height: max(rect.height, 1))
    }
}
