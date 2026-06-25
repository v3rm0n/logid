import CoreGraphics
import Foundation

/// Switches macOS Desktops (Spaces), replicating Mouser's approach: drive the
/// system "Move left/right a space" symbolic hotkeys (IDs 79 / 81) via the
/// private CGS API, temporarily enabling the binding if the user has it turned
/// off. Falls back to a plain Ctrl+Arrow keystroke if the private API is
/// unavailable.
enum SpaceSwitcher {
    private static let spaceLeftHotkey: UInt32 = 79
    private static let spaceRightHotkey: UInt32 = 81

    // Dedicated source so synthetic keystrokes don't inherit hardware modifiers.
    private static let source = CGEventSource(stateID: .hidSystemState)

    // The hotkey dance briefly sleeps (so WindowServer consumes the keystroke
    // before we restore the binding); run it off the event-tap thread so the
    // tap callback returns immediately and is never disabled for being slow.
    private static let queue = DispatchQueue(label: "com.maido.logid.spaceswitcher")

    static func left() { post(spaceLeftHotkey) }
    static func right() { post(spaceRightHotkey) }

    private static func post(_ hotkey: UInt32) {
        queue.async {
            if CGSPrivate.available, let binding = CGSPrivate.binding(for: hotkey) {
                let wasEnabled = CGSPrivate.isEnabled(hotkey)
                if !wasEnabled { CGSPrivate.setEnabled(hotkey, true) }
                postKey(
                    virtualKey: CGKeyCode(binding.virtualKey),
                    flags: CGEventFlags(rawValue: UInt64(binding.modifiers))
                )
                // Let WindowServer act on the shortcut before we restore state.
                Thread.sleep(forTimeInterval: 0.05)
                if !wasEnabled { CGSPrivate.setEnabled(hotkey, false) }
            } else {
                // Fallback: plain Ctrl+Arrow. Only works if the user already has
                // the Mission Control space shortcut enabled.
                let key: CGKeyCode = (hotkey == spaceLeftHotkey) ? 0x7B : 0x7C
                postKey(virtualKey: key, flags: .maskControl)
            }
        }
    }

    private static func postKey(virtualKey: CGKeyCode, flags: CGEventFlags) {
        guard let down = CGEvent(keyboardEventSource: source, virtualKey: virtualKey, keyDown: true),
              let up = CGEvent(keyboardEventSource: source, virtualKey: virtualKey, keyDown: false)
        else { return }
        down.flags = flags
        up.flags = flags
        down.post(tap: .cgSessionEventTap)
        up.post(tap: .cgSessionEventTap)
    }
}
