import AppKit
import Carbon.HIToolbox

/// Pano'yu açan klavye kısayolunu yönetir.
/// - ⌘V modu: bir CGEvent tap ile ⌘V yakalanır ve normal yapıştırma yerine pano geçmişi açılır
///   (Erişilebilirlik izni gerekir; izin yoksa geçici olarak ⌘⇧V kullanılır).
/// - ⌘⇧V / ⌥V modları: Carbon global kısayolu (izin gerektirmez).
final class HotkeyManager {
    enum Mode: String, CaseIterable {
        case commandV
        case commandShiftV
        case optionV

        var title: String {
            switch self {
            case .commandV: return "⌘V  (normal yapıştırmanın yerine)"
            case .commandShiftV: return "⌘⇧V"
            case .optionV: return "⌥V"
            }
        }

        var shortTitle: String {
            switch self {
            case .commandV: return "⌘V"
            case .commandShiftV: return "⌘⇧V"
            case .optionV: return "⌥V"
            }
        }
    }

    /// Pano'nun gönderdiği sentetik ⌘V olaylarını işaretlemek için ("PANO").
    static let syntheticMarker: Int64 = 0x50414E4F
    private static let defaultsKey = "hotkeyMode"

    var mode: Mode {
        didSet {
            UserDefaults.standard.set(mode.rawValue, forKey: Self.defaultsKey)
            start()
        }
    }

    /// Kısayola basıldığında.
    var onTrigger: () -> Void = {}
    /// ⌘V modunda panel açıkken tekrar ⌘V'ye basıldığında (seçili öğeyi yapıştır).
    var onRepeatWhileOpen: () -> Void = {}
    var isPopupOpen: () -> Bool = { false }

    /// ⌘V modu seçili ama izin olmadığı için ⌘⇧V'ye düşüldü mü?
    private(set) var usingFallback = false
    var activeShortcutTitle: String { usingFallback ? Mode.commandShiftV.shortTitle : mode.shortTitle }

    private var hotKeyRef: EventHotKeyRef?
    private var handlerRef: EventHandlerRef?
    private var eventTap: CFMachPort?
    private var tapSource: CFRunLoopSource?
    private var retryTimer: Timer?

    init() {
        let stored = UserDefaults.standard.string(forKey: Self.defaultsKey) ?? ""
        mode = Mode(rawValue: stored) ?? .commandV
        installCarbonHandler()
    }

    func start() {
        stop()
        switch mode {
        case .commandV:
            if !startEventTap() {
                usingFallback = true
                registerCarbonHotKey(modifiers: UInt32(cmdKey | shiftKey))
                let timer = Timer(timeInterval: 2.0, repeats: true) { [weak self] t in
                    guard let self else { t.invalidate(); return }
                    if AXIsProcessTrusted(), self.startEventTap() {
                        self.unregisterCarbonHotKey()
                        self.usingFallback = false
                        t.invalidate()
                        self.retryTimer = nil
                    }
                }
                RunLoop.main.add(timer, forMode: .common)
                retryTimer = timer
            }
        case .commandShiftV:
            registerCarbonHotKey(modifiers: UInt32(cmdKey | shiftKey))
        case .optionV:
            registerCarbonHotKey(modifiers: UInt32(optionKey))
        }
    }

    func stop() {
        retryTimer?.invalidate()
        retryTimer = nil
        usingFallback = false
        unregisterCarbonHotKey()
        stopEventTap()
    }

    fileprivate func fire(fromCommandV: Bool) {
        if fromCommandV && isPopupOpen() {
            onRepeatWhileOpen()
        } else {
            onTrigger()
        }
    }

    // MARK: - Carbon

    private func installCarbonHandler() {
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let ptr = Unmanaged.passUnretained(self).toOpaque()
        InstallEventHandler(GetApplicationEventTarget(), { _, _, userData in
            guard let userData else { return noErr }
            let manager = Unmanaged<HotkeyManager>.fromOpaque(userData).takeUnretainedValue()
            DispatchQueue.main.async { manager.fire(fromCommandV: false) }
            return noErr
        }, 1, &spec, ptr, &handlerRef)
    }

    private func registerCarbonHotKey(modifiers: UInt32) {
        unregisterCarbonHotKey()
        let id = EventHotKeyID(signature: OSType(0x50414E4F), id: 1)
        let status = RegisterEventHotKey(UInt32(kVK_ANSI_V), modifiers, id, GetApplicationEventTarget(), 0, &hotKeyRef)
        if status != noErr { NSLog("Pano: kısayol kaydedilemedi (\(status))") }
    }

    private func unregisterCarbonHotKey() {
        if let hotKeyRef { UnregisterEventHotKey(hotKeyRef) }
        hotKeyRef = nil
    }

    // MARK: - Event tap (⌘V)

    private func startEventTap() -> Bool {
        stopEventTap()
        let mask = CGEventMask(1 << CGEventType.keyDown.rawValue)
        let ptr = Unmanaged.passUnretained(self).toOpaque()
        guard let tap = CGEvent.tapCreate(tap: .cgSessionEventTap,
                                          place: .headInsertEventTap,
                                          options: .defaultTap,
                                          eventsOfInterest: mask,
                                          callback: panoEventTapCallback,
                                          userInfo: ptr) else { return false }
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        eventTap = tap
        tapSource = source
        return true
    }

    private func stopEventTap() {
        if let eventTap { CGEvent.tapEnable(tap: eventTap, enable: false) }
        if let tapSource { CFRunLoopRemoveSource(CFRunLoopGetMain(), tapSource, .commonModes) }
        eventTap = nil
        tapSource = nil
    }

    fileprivate func handleTap(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let eventTap { CGEvent.tapEnable(tap: eventTap, enable: true) }
            return Unmanaged.passUnretained(event)
        }
        guard type == .keyDown,
              event.getIntegerValueField(.eventSourceUserData) != Self.syntheticMarker,
              event.getIntegerValueField(.keyboardEventKeycode) == Int64(kVK_ANSI_V) else {
            return Unmanaged.passUnretained(event)
        }
        let relevant: CGEventFlags = [.maskCommand, .maskShift, .maskAlternate, .maskControl]
        guard event.flags.intersection(relevant) == .maskCommand else {
            return Unmanaged.passUnretained(event)
        }
        // Basılı tutunca tekrar tekrar açılmasın.
        if event.getIntegerValueField(.keyboardEventAutorepeat) == 0 {
            DispatchQueue.main.async { self.fire(fromCommandV: true) }
        }
        return nil
    }
}

private func panoEventTapCallback(proxy: CGEventTapProxy, type: CGEventType, event: CGEvent,
                                  refcon: UnsafeMutableRawPointer?) -> Unmanaged<CGEvent>? {
    guard let refcon else { return Unmanaged.passUnretained(event) }
    let manager = Unmanaged<HotkeyManager>.fromOpaque(refcon).takeUnretainedValue()
    return manager.handleTap(type: type, event: event)
}
