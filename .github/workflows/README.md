# HackintoshFPGUI

The **Fingerprint & Password** pane for System Settings, and the Touch ID-style
panel for administrator requests, for HackintoshFP (the
fingerprint service for the Huawei MateBook 16's Goodix 27c6:5125 reader).

This repo is only the GUI. It talks to HackintoshFP's service (`hfpd`) and needs
**HackintoshFP 0.13 or later** installed. Without it, the pane opens and says so.

## What you get

**Fingerprint & Password** (at the bottom of the System Settings sidebar):

- Your fingerprints as tiles: click a name to rename it, hover and click **×**
  to delete it (asks for your password), **Add Fingerprint** to enroll one
  (name, password, then the ridges light up as you touch the reader).
- **Use fingerprint for**:
  - Unlocking your Mac (a touch also wakes a display that has gone dark)
  - Password autofill (types your login password into macOS's own prompt
    when Safari or Passwords asks for it)
  - Approving administrator requests (whole Mac, an administrator's password)
  - Using sudo in Terminal (whole Mac, an administrator's password)
  - Showing a hint on the lock screen (whole Mac, an administrator's password)
- Login password: **Change…** opens Apple's own password change, which also
  keeps your keychain in step. Afterwards, update the stored copy here
  (**Update…**); the pane tells you when it's out of date.
- Banners when the reader isn't responding, or when your password is needed to
  turn fingerprint back on (after a restart, 48 hours, or 5 misses).
- Light and dark mode follow the system.

**The administrator-request panel**: when an app asks for an administrator, a
panel shows the app's icon and name, what it's asking for, and the fingerprint
symbol. Touch the reader to approve. **Use Password…** brings up macOS's normal
password dialog. **Cancel** cancels the request. After a miss it shakes and says
how many tries are left. Without this app installed, the service shows its small
built-in notice instead.

The fingerprint symbol in the pane and the panel is macOS's own `touchid` SF
Symbol, drawn by the system at run time. The enrollment drawing and the sidebar
icon are this project's own artwork (`Resources/PaneIcon.svg`). The icon has
extra transparent space on its right, so the sidebar leaves a gap between the
icon and the name.

## Install

Download the package from the latest **Build HackintoshFPGUI** run (Actions →
the run → Artifacts → `HackintoshFPGUI-pkg`), unzip it and open the `.pkg`.
Then open **System Settings** and scroll the sidebar to the bottom.

The panel app starts at login for everyone (a LaunchAgent), and right away for
you after installing.

## Uninstall

```sh
sudo "/Library/Application Support/HackintoshFPGUI/uninstall.sh"
```
This removes only the GUI. Your fingerprints and the service stay
(`sudo hfp-uninstall` removes those).

## Building

macOS with Xcode's command line tools:

```sh
make        # build/FingerprintPassword.prefPane and build/HFPPrompt.app (universal)
make pkg    # build/HackintoshFPGUI-<version>.pkg
```
CI (`.github/workflows/build.yml`, runner `macos-26-intel`) builds both, loads
the pane the way System Settings does, starts the panel app, and installs and
uninstalls the package.

## Renaming

Every name lives in **`config.sh`**: the project/package name, the pane's title,
bundle file names, bundle identifiers, the LaunchAgent label and the install
folder. The build scripts, the Info.plists, the installer scripts and a
generated `BuildConfig.swift` all read it. The only other place is the
`@objc(HFPFingerprintPane)` name in `Pane/FingerprintPane.swift`, which must
match `PANE_CLASS`. Renaming the GitHub repo itself needs no change here.

## Layout

| Path | What |
|---|---|
| `config.sh` | names and versions |
| `Shared/CHFP/` | `hfp-protocol.h` (a copy from HackintoshFP; `scripts/sync-protocol.sh` refreshes it) and `hfp_client.c`, the XPC bridge |
| `Shared/*.swift` | the Swift client and the fingerprint drawings |
| `Pane/` | the System Settings pane (SwiftUI in an `NSPreferencePane`) |
| `Prompt/` | the administrator-request panel app |
| `Resources/` | the sidebar icon (SVG source + iconset) |
| `launchd/`, `pkg/`, `scripts/` | LaunchAgent, installer scripts, build scripts |

## Licence

GPL-2.0-or-later, like HackintoshFP.
