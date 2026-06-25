import Foundation

/// Thin bindings to the private CoreGraphics "symbolic hotkey" API, resolved at
/// runtime via dlsym (same approach Mouser uses via ctypes). These let us read
/// the key combo macOS has bound to a system action and toggle whether that
/// binding is active — so we can switch Spaces even when the user has the
/// Mission Control space shortcuts disabled.
enum CGSPrivate {
    typealias GetValueFn = @convention(c) (
        UInt32,
        UnsafeMutablePointer<UInt16>,
        UnsafeMutablePointer<UInt16>,
        UnsafeMutablePointer<UInt32>
    ) -> Int32
    typealias IsEnabledFn = @convention(c) (UInt32) -> Bool
    typealias SetEnabledFn = @convention(c) (UInt32, Bool) -> Int32

    private static let handle: UnsafeMutableRawPointer? = dlopen(
        "/System/Library/Frameworks/ApplicationServices.framework/ApplicationServices",
        RTLD_LAZY
    )

    private static func sym<T>(_ name: String, _ type: T.Type) -> T? {
        // Try the framework handle first, then the global scope (RTLD_DEFAULT).
        let ptr = handle.flatMap { dlsym($0, name) }
            ?? dlsym(UnsafeMutableRawPointer(bitPattern: -2), name)
        guard let ptr = ptr else { return nil }
        return unsafeBitCast(ptr, to: T.self)
    }

    private static let getValueFn = sym("CGSGetSymbolicHotKeyValue", GetValueFn.self)
    private static let isEnabledFn = sym("CGSIsSymbolicHotKeyEnabled", IsEnabledFn.self)
    private static let setEnabledFn = sym("CGSSetSymbolicHotKeyEnabled", SetEnabledFn.self)

    static var available: Bool {
        getValueFn != nil && isEnabledFn != nil && setEnabledFn != nil
    }

    /// The (virtualKey, modifiers) currently bound to a symbolic hotkey, or nil.
    static func binding(for hotkey: UInt32) -> (virtualKey: UInt16, modifiers: UInt32)? {
        guard let getValueFn = getValueFn else { return nil }
        var keyEquivalent: UInt16 = 0
        var virtualKey: UInt16 = 0
        var modifiers: UInt32 = 0
        guard getValueFn(hotkey, &keyEquivalent, &virtualKey, &modifiers) == 0 else { return nil }
        return (virtualKey, modifiers)
    }

    static func isEnabled(_ hotkey: UInt32) -> Bool {
        isEnabledFn?(hotkey) ?? false
    }

    @discardableResult
    static func setEnabled(_ hotkey: UInt32, _ on: Bool) -> Bool {
        guard let setEnabledFn = setEnabledFn else { return false }
        return setEnabledFn(hotkey, on) == 0
    }
}
