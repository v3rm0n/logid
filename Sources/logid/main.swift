import Foundation

if CommandLine.arguments.dropFirst().first == "--help" {
    print("Usage: logid")
    print("Remap Logitech mouse side buttons to switch macOS Desktops.")
    exit(0)
}

// Unbuffered stdout so launchd's log file stays current.
setbuf(stdout, nil)

func log(_ message: String) {
    let ts = ISO8601DateFormatter().string(from: Date())
    print("[\(ts)] \(message)")
}

// A modifying CGEventTap requires Accessibility trust. Without it, prompt the
// user and exit; launchd's KeepAlive relaunches us (~every 10s) so the daemon
// comes up on its own once permission is granted — no manual restart needed.
guard Permissions.isTrusted() else {
    Permissions.requestTrust()
    log("Accessibility permission not granted. Grant it to this binary in "
        + "System Settings → Privacy & Security → Accessibility, then it will "
        + "relaunch automatically.")
    exit(1)
}

guard EventTap.shared.install() else {
    log("Failed to create event tap (Accessibility permission may have been revoked).")
    exit(1)
}

log("logid started: tap installed. Back → previous Desktop, Forward → next Desktop.")
CFRunLoopRun()
