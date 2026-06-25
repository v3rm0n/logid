import CoreGraphics
import Foundation

/// Session-level, modifying event tap that swallows the MX Master side buttons
/// and turns them into Desktop switches.
final class EventTap {
    static let shared = EventTap()
    private init() {}

    private var tap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?

    // Standard HID mouse button numbers: 0=left 1=right 2=middle 3=back 4=forward.
    private static let backButton: Int64 = 3
    private static let forwardButton: Int64 = 4

    func install() -> Bool {
        let mask: CGEventMask =
            (1 << CGEventType.otherMouseDown.rawValue) |
            (1 << CGEventType.otherMouseUp.rawValue)

        // Non-capturing closure (only references a global) → usable as the
        // C CGEventTapCallBack function pointer.
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: { _, type, event, _ in
                EventTap.shared.handle(type: type, event: event)
            },
            userInfo: nil
        ) else {
            return false
        }

        self.tap = tap
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        self.runLoopSource = source
        CFRunLoopAddSource(CFRunLoopGetCurrent(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        return true
    }

    private func handle(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        // macOS disables a tap whose callback is slow or after certain input;
        // re-arm it and pass the event along.
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap = tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return Unmanaged.passUnretained(event)
        }

        let button = event.getIntegerValueField(.mouseEventButtonNumber)
        switch button {
        case EventTap.backButton:
            if type == .otherMouseDown { SpaceSwitcher.left() }
            return nil // consume the matching down AND up
        case EventTap.forwardButton:
            if type == .otherMouseDown { SpaceSwitcher.right() }
            return nil
        default:
            return Unmanaged.passUnretained(event)
        }
    }
}
