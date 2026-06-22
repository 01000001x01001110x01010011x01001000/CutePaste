import AppKit
import CoreGraphics

/// Listens (read-only) for ⌘C / ⌘X / ⌘V system-wide via a CGEvent tap.
/// Read-only means it never swallows the keystroke — the real copy/paste
/// still happens. Requires Accessibility permission.
final class EventTapMonitor {

    /// Called on the main thread when a clipboard shortcut is detected.
    var onAction: ((ClipAction) -> Void)?

    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?

    // US keycodes for the letter keys (layout-independent positions).
    private static let keyC: Int64 = 8
    private static let keyX: Int64 = 7
    private static let keyV: Int64 = 9

    /// Returns true if the tap was created (i.e. Accessibility is granted).
    @discardableResult
    func start() -> Bool {
        let mask: CGEventMask = 1 << CGEventType.keyDown.rawValue

        let callback: CGEventTapCallBack = { _, type, event, refcon in
            guard let refcon else { return Unmanaged.passUnretained(event) }
            let monitor = Unmanaged<EventTapMonitor>.fromOpaque(refcon).takeUnretainedValue()

            // The system can disable the tap; re-enable and move on.
            if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                if let tap = monitor.eventTap {
                    CGEvent.tapEnable(tap: tap, enable: true)
                }
                return Unmanaged.passUnretained(event)
            }

            guard type == .keyDown else { return Unmanaged.passUnretained(event) }

            // Ignore key repeats so holding the combo doesn't spam animations.
            if event.getIntegerValueField(.keyboardEventAutorepeat) != 0 {
                return Unmanaged.passUnretained(event)
            }

            let flags = event.flags
            // Command down, and no other "command-key" modifiers that would
            // make it a different shortcut.
            let hasCommand = flags.contains(.maskCommand)
            let hasOtherMods = flags.contains(.maskControl)
                || flags.contains(.maskAlternate)
                || flags.contains(.maskShift)

            if hasCommand && !hasOtherMods {
                let keycode = event.getIntegerValueField(.keyboardEventKeycode)
                let action: ClipAction?
                switch keycode {
                case EventTapMonitor.keyC: action = .copy
                case EventTapMonitor.keyX: action = .cut
                case EventTapMonitor.keyV: action = .paste
                default: action = nil
                }
                if let action {
                    DispatchQueue.main.async { monitor.onAction?(action) }
                }
            }

            return Unmanaged.passUnretained(event)
        }

        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .listenOnly,
            eventsOfInterest: mask,
            callback: callback,
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else {
            AppDelegate.writeStatus("tapCreate returned nil (trusted=\(AXIsProcessTrusted()))")
            return false
        }

        eventTap = tap
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        runLoopSource = source
        CFRunLoopAddSource(CFRunLoopGetCurrent(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        return true
    }

    func stop() {
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
        }
        if let source = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetCurrent(), source, .commonModes)
        }
        eventTap = nil
        runLoopSource = nil
    }
}
