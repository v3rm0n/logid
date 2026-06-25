import ApplicationServices

enum Permissions {
    /// True if the process already has Accessibility (AX) trust.
    static func isTrusted() -> Bool {
        AXIsProcessTrusted()
    }

    /// Triggers the system prompt that adds this binary to the
    /// Privacy & Security → Accessibility list (left unchecked for the user).
    @discardableResult
    static func requestTrust() -> Bool {
        // kAXTrustedCheckOptionPrompt is imported inconsistently across SDKs
        // (CFString! vs Unmanaged<CFString>); its documented string value is
        // stable, so use it directly to avoid build-time ambiguity.
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }
}
