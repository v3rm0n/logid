# logid

A tiny macOS background daemon that remaps the **back** and **forward** side buttons of
a Logitech MX Master mouse to switch between macOS Desktops (Spaces):

- **Back** → previous Desktop
- **Forward** → next Desktop

It exists to replace LogiOptions+ / [Mouser](https://github.com/TomBadash/Mouser) for this
one job. Instead of a multi-hundred-MB app, it's a single dependency-free Swift executable
that uses only system frameworks, idles at a few MB of RAM and ~0% CPU (fully event-driven),
and starts automatically at login.

## How it works

A session-level [`CGEventTap`](https://developer.apple.com/documentation/coregraphics/cgevent)
intercepts mouse button events. The MX Master's side buttons arrive as **standard HID mouse
buttons 3 (back) and 4 (forward)** — over both Bluetooth and the Logi Bolt receiver — so no
Logitech driver is needed to see them. The daemon swallows those events and triggers the
system's "Move left/right a space" action.

To switch Spaces it uses the same mechanism as Mouser: the private CoreGraphics **symbolic
hotkey** API (`CGSGetSymbolicHotKeyValue` / `CGSIsSymbolicHotKeyEnabled` /
`CGSSetSymbolicHotKeyEnabled`, hotkey IDs 79 / 81). It reads the exact key combo macOS has
bound to the action, **temporarily enables that binding if you have it turned off**, posts the
keystroke with the precise registered modifiers, then restores the original state. That's why
it works even when the Mission Control space shortcuts are disabled. If the private API is ever
unavailable, it falls back to a plain Ctrl+←/→ keystroke.

## Requirements

- macOS 11+ and a Swift 5.9+ toolchain (Xcode 15+, or equivalent Command Line Tools).
- The **Accessibility** permission — the event tap modifies events, so macOS requires it.
- More than one Desktop, so there's somewhere to switch to (Mission Control → `+`). The
  "Move left/right a space" shortcut does **not** need to be enabled manually — logid toggles
  it on for the instant it fires the keystroke.

## Install

### Homebrew

If you previously installed the manual LaunchAgent, run `scripts/uninstall.sh` from
your LogID checkout first so only the Homebrew service handles mouse events.

```sh
brew install v3rm0n/tap/logid
brew services start logid
```

Run this as your logged-in user so the service starts in your desktop session at login.

To install LogID and manage the service with `brew bundle`, add this to your Brewfile:

```ruby
tap "v3rm0n/tap"
brew "v3rm0n/tap/logid", trusted: true, restart_service: :changed
```

On each Mac, grant the Homebrew binary Accessibility access in **System Settings →
Privacy & Security → Accessibility**. If it is missing from the list, use **+** and
press `⌘⇧G` to navigate to the path printed by:

```sh
printf '%s/bin/logid\n' "$(brew --prefix logid)"
```

LogID retries automatically after you grant access. macOS may ask you to grant it
again after an upgrade replaces the binary.

```sh
brew services info logid
tail -f "$(brew --prefix)/var/log/logid.log"
brew services stop logid
brew uninstall logid
```

### Manual install

```sh
scripts/install.sh
```

This builds a release binary, copies it to `~/.local/bin/logid`, signs it if a signing
certificate is available (see [below](#persist-the-accessibility-grant-across-rebuilds)),
installs a LaunchAgent at `~/Library/LaunchAgents/com.maido.logid.plist`, and starts it.

On first run macOS prompts for Accessibility (or add `~/.local/bin/logid` manually under
System Settings → Privacy & Security → Accessibility). After granting, the daemon relaunches
itself within a few seconds; you can also force it:

```sh
launchctl kickstart -k gui/$(id -u)/com.maido.logid
```

## Start the manual install on login

Automatic. The installed LaunchAgent has `RunAtLoad` set, and anything in
`~/Library/LaunchAgents` is loaded by `launchd` at every login, so logid is running before you
reach the desktop. (It must be a per-user *Agent*, not a system *Daemon* — a session event tap
needs your GUI login session.)

Turn off auto-start without uninstalling:

```sh
launchctl bootout gui/$(id -u)/com.maido.logid    # stops it now; returns at next login
```

To stop it returning at login too, remove the plist (or just run `scripts/uninstall.sh`).

## Persist the Accessibility grant across rebuilds

These signing instructions apply to the manual install.

By default each rebuild produces an unsigned binary with a new code hash, so macOS treats it as
a new app and makes you re-grant Accessibility. To stop that, sign every build with a **stable
self-signed code-signing certificate** — then the grant is keyed to the certificate identity,
which never changes.

**One-time: create the certificate** (this part needs the GUI — the trust step can't be
scripted):

1. Open **Keychain Access** → menu **Certificate Assistant → Create a Certificate…**
2. **Name:** `logid-codesign`
3. **Identity Type:** Self Signed Root
4. **Certificate Type:** **Code Signing**
5. **Create** → accept the warning → **Done**. It lands in your **login** keychain.

Then re-run `scripts/install.sh`. It auto-detects the cert and signs the binary
(`codesign --sign logid-codesign --identifier com.maido.logid`). If a "codesign wants to use a
key in your keychain" prompt appears, click **Always Allow**. Grant Accessibility **one** more
time to the now-signed binary; after that, every future rebuild keeps the grant.

- The cert shows as "not trusted" in Keychain Access — that's fine. Trust is only needed to
  *verify* a signature, not to *sign* with it, and signing is all we need for a stable identity.
- Use a different cert name by setting `LOGID_CERT=my-name` before running the script.

## Manual install logs

```sh
tail -f ~/Library/Logs/logid.log
```

## Troubleshooting

**Buttons don't switch Desktops, and Ctrl+arrow escape codes (`^[[1;5C`) appear in a terminal.**
The keystroke is being synthesized but not consumed as a Space switch. Make sure you have
**more than one Desktop**. (This is also the symptom that's fixed by posting the system's exact
registered modifiers, which logid now does.)

**macOS keeps re-asking for Accessibility / the daemon relaunches every ~10 s.**
The grant was dropped because the binary is unsigned and its code hash changed on rebuild. Set
up signing — see [Persist the Accessibility grant across rebuilds](#persist-the-accessibility-grant-across-rebuilds).

**Check it's alive:**

Use `brew services info logid` for Homebrew or check the manual LaunchAgent:

```sh
launchctl print gui/$(id -u)/com.maido.logid | grep "state ="
```

## Uninstall the manual install

```sh
scripts/uninstall.sh
```

Removes the LaunchAgent and the installed binary. You can also delete the `logid` entry under
System Settings → Privacy & Security → Accessibility.

## Project layout

```
Package.swift                     SwiftPM executable, no dependencies
Sources/logid/
  main.swift                      entry point: check permission, install tap, run loop
  Permissions.swift               Accessibility (AXIsProcessTrusted) check + prompt
  EventTap.swift                  CGEventTap; consumes side buttons, re-arms on timeout
  SpaceSwitcher.swift             drives the space-switch symbolic hotkeys
  CGSPrivate.swift                dlsym bindings to the private CGS symbolic-hotkey API
scripts/
  com.maido.logid.plist           LaunchAgent template
  install.sh / uninstall.sh       build + sign + (un)load
```

## Notes

- The remap is **global** — mouse back/forward no longer navigate in browsers / Finder.
- The manual install path is stable (`~/.local/bin/logid`); combined with signing, the Accessibility
  grant is durable across rebuilds.

## Credits

Space-switching approach adapted from [Mouser](https://github.com/TomBadash/Mouser)
(`core/key_simulator.py`).

## License

[MIT](LICENSE).
