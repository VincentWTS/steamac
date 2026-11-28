import AppKit
import ApplicationServices

/// Active filtering is necessary: NSApplication receives keys after macOS handles Spaces.
/// No system shortcuts or preferences are changed. All callbacks run on the main run loop.
final class ControlArrowCapture {
    var isFocused: () -> Bool = { false }
    var deliver: (NSEvent) -> Bool = { _ in false }
    var releaseKeys: () -> Void = {}
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    private var held = Set<Int64>()
    private var menuDepth = 0
    private var observers: [NSObjectProtocol] = []
    private var reportedPermission = false
    private var diagnosticCount = 0

    init() {
        let center = NotificationCenter.default
        observers.append(center.addObserver(forName: NSMenu.didBeginTrackingNotification, object: nil, queue: .main) { [weak self] _ in
            self?.menuDepth += 1
            self?.reset()
        })
        observers.append(center.addObserver(forName: NSMenu.didEndTrackingNotification, object: nil, queue: .main) { [weak self] _ in
            if let self { self.menuDepth = max(0, self.menuDepth - 1) }
        })
    }

    func start() {
        guard tap == nil else { return }
        guard AXIsProcessTrusted() else {
            if !reportedPermission {
                NSLog("Control-arrow capture requires Accessibility permission; system shortcuts remain unchanged")
                reportedPermission = true
            }
            return
        }
        let mask = (CGEventMask(1) << CGEventType.keyDown.rawValue) | (CGEventMask(1) << CGEventType.keyUp.rawValue)
            | (CGEventMask(1) << CGEventType.flagsChanged.rawValue)
        guard let tap = CGEvent.tapCreate(tap: .cghidEventTap, place: .headInsertEventTap,
            options: .defaultTap, eventsOfInterest: mask, callback: { _, type, event, context in
                guard let context else { return Unmanaged.passUnretained(event) }
                return Unmanaged<ControlArrowCapture>.fromOpaque(context).takeUnretainedValue().handle(type, event)
            }, userInfo: Unmanaged.passUnretained(self).toOpaque()) else {
            NSLog("Control-arrow capture: event tap unavailable; leaving system shortcuts unchanged")
            return
        }
        self.tap = tap
        source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        NSLog("Control-arrow HID capture ready (focused VM window only)")
    }

    func reset() {
        if !held.isEmpty { releaseKeys() }
        held.removeAll()
    }

    private func handle(_ type: CGEventType, _ event: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            NSLog("Control-arrow capture: tap disabled (%u), reenabling", type.rawValue)
            reset()
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return Unmanaged.passUnretained(event)
        }
        let key = event.getIntegerValueField(.keyboardEventKeycode)
        let focused = isFocused()
        // Bounded diagnostics for this shortcut only, never general keyboard input.
        let diagnose = type == .keyDown && (123...126).contains(key)
            && event.flags.contains(.maskControl) && diagnosticCount < 12
        if diagnose {
            diagnosticCount += 1
            NSLog("Control-arrow capture: shortcut received, focused=%d menuDepth=%d", focused ? 1 : 0, menuDepth)
        }
        guard focused, menuDepth == 0 else {
            reset()
            return Unmanaged.passUnretained(event)
        }
        // Deliver Control state on the same run loop path as captured arrows, so a queued
        // AppKit flagsChanged cannot arrive after the arrow. Never forward these twice.
        if type == .flagsChanged && (key == 59 || key == 62) {
            guard let native = NSEvent(cgEvent: event), deliver(native) else {
                return Unmanaged.passUnretained(event)
            }
            return nil
        }
        // Arrow scan codes: left, right, down, up. Preserve Ctrl+Cmd/Option combinations.
        let controlOnly = event.flags.contains(.maskControl)
            && event.flags.intersection([.maskCommand, .maskAlternate, .maskShift]).isEmpty
        let begin = type == .keyDown && (123...126).contains(key) && controlOnly
        guard begin || held.contains(key) else { return Unmanaged.passUnretained(event) }
        guard let native = NSEvent(cgEvent: event), deliver(native) else {
            return Unmanaged.passUnretained(event)
        }
        if diagnose { NSLog("Control-arrow capture: delivered to guest and suppressed") }
        if type == .keyDown { held.insert(key) }
        if type == .keyUp { held.remove(key) }
        return nil
    }

    deinit {
        observers.forEach(NotificationCenter.default.removeObserver)
        if let tap { CGEvent.tapEnable(tap: tap, enable: false); CFMachPortInvalidate(tap) }
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
    }
}
