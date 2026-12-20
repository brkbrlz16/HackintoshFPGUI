# HackintoshFPGUI

The **Fingerprint & Password** pane for System Settings, and the Touch ID-style
panel for administrator requests, for HackintoshFP (the
fingerprint service for the Huawei MateBook 16's Goodix 27c6:5125 reader).

This repo is only the GUI. It talks to HackintoshFP's service (`hfpd`) and needs
**HackintoshFP 0.14.16 or later** (0.1.14 shows the panel for autofill too; 0.1.11+ looks for it in `/usr/local/hackintoshfp`) installed. Without it, the pane opens and says so
(and, when the service is installed but switched off, offers **Turn On…**).

## What you get

**Fingerprint & Password** (at the bottom of the System Settings sidebar):

- Your fingerprints as tiles: click a name to rename it, hover and click **×**
  to delete it (asks for your password), **Add Fingerprint** to enroll one
  (name, password, then the ridges light up as you touch the reader; halfway, an
  "Adjust Your Grip" screen asks for the edges of your fingertip, then Continue).
  After your **first** finger, a "Use Fingerprint For" sheet offers the switches
  below, all ticked except waking from sleep - like a Mac's Touch ID setup. Every
  switch starts off on a new install.
- **Use fingerprint for**:
  - Unlocking your Mac (a touch also wakes a display that has gone dark)
  - Waking your Mac from sleep (whole Mac: the reader stays on during sleep, a
    touch wakes the Mac and the next touch unlocks it)
  - Filling macOS password prompts (types your login password where macOS
    asks for it: opening Passwords, Safari's Other Passwords…)
  - Approving administrator requests (whole Mac, an administrator's password)
  - Using sudo in Terminal (whole Mac, an administrator's password)
  - Showing a hint on the lock screen (whole Mac, an administrator's password):
    "Touch the fingerprint reader to unlock", or that your password is needed
    after 48 hours; your own message otherwise
- Login password: **Change…** opens Apple's own password change, which also
  keeps your keychain in step. Afterwards, update the stored copy here
  (**Update…**); the pane tells you when it's out of date.
- **Recalibrate…**: measures the empty reader again (keep your finger off,
  then one touch confirms). The fix when every finger matches poorly.
- Banners when the reader isn't responding, when your password is needed to
  turn fingerprint back on (after a restart, 48 hours, 5 misses or logging out),
  when the unlock helper isn't allowed in Accessibility, or when the service is
  switched off or paused (**Turn On…** switches it back on, through macOS's admin
  dialog).
- **Uninstall…** at the bottom removes everything - the fingerprint service,
  your fingerprints, every setting, the logs and this pane - then closes System
  Settings. macOS's own admin dialog approves it (a fingerprint works).
- Light and dark mode follow the system.

**The administrator-request panel**: when an app asks for an administrator, a
panel shows the app's icon and name, what it's asking for, and the fingerprint
symbol. Touch the reader to approve, or choose **Use Password…** (or press Esc)
for macOS's normal password dialog, where Cancel ends the request. There's no
Cancel in the panel itself: macOS doesn't let it end a request. After a miss it
shakes and says how many tries are left. The same panel appears when you run **sudo** in
Terminal: Use Password… goes back to the password prompt in Terminal. Without
this app installed, the service shows its small built-in notice instead.

The fingerprint symbol in the pane and the panel is macOS's own `touchid` SF
Symbol, drawn by the system at run time. The enrollment drawing and the sidebar
icon are this project's own artwork: since 0.1.6 the icon (`Resources/PaneIcon.svg`) is the
enrollment and calibration drawing itself (since 0.1.9 every other ring, to stay readable at
sidebar size), in white on HuaweiSMCGUI's neutral gray tile (0.1.10). While the pane is open, touching the sensor lights up the finger that matched (needs HackintoshFP 0.14.10). 0.1.12 rewords the pane and the panel after Apple's Touch ID wording ("sensor", US spelling) and adds a note about the highlight under the fingerprints; 0.1.13 keeps that note's space reserved, so the page height never changes after the pane opens (System Settings measures it only once, and 0.1.12 could push the top out of view). 0.1.14 shows the panel while autofill waits for a finger ("Passwords wants to fill in your login password…"), without taking the focus from the password field.

Layout and sidebar icon follow HuaweiSMCGUI, where they're proven on Tahoe:
- System Settings sizes an old-style pane once, when it loads. So the page is
  660 pt wide, its height is measured before System Settings reads it, and
  every row is always present so the height never changes.
- The sidebar icon is an asset-catalog image (`SidebarIcon`) with the tile
  centred and a 10% margin all round. The sidebar label starts with a
  four-per-em space (U+2005, as HuaweiSMC's) for the gap between icon and name,
  then a word joiner (U+2060), and the name's spaces are no-break spaces: the
  label can't wrap onto a second line.

The **?** at the bottom right opens this repository (`HELP_URL` in
`config.sh`).

## Install

Download the package from the latest **Build HackintoshFPGUI** run (Actions →
the run → Artifacts → `HackintoshFPGUI-pkg`), unzip it and open the `.pkg`.
Then open **System Settings** and scroll the sidebar to the bottom.

The panel app starts at login for everyone (a LaunchAgent), and right away for
you after installing.

## Uninstall

**Uninstall…** in the pane, or `sudo hfp-uninstall`, removes everything: the
service and this GUI. To remove only the GUI:
```sh
sudo "/Library/Application Support/HackintoshFPGUI/uninstall.sh"
```

## Building

macOS with Xcode's command line tools:

```sh
make        # build/FingerprintPassword.prefPane and build/HFPPrompt.app (Intel; ARCHS in config.sh)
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

## Credits and licence

- **[HackintoshFP](https://github.com/brkbrlz16/HackintoshFP)** does the actual work; this
  pane and the panel only talk to it. Its README lists where its code comes from (Rockytkg's
  Linux driver, SIGFM, RidgeKey). None of the reader or matcher code is in this repository.
- **[RidgeKey](https://github.com/labrouss/ridgeKey)** by Konstantinos (labrouss) (MIT, see
  `LICENSE-RidgeKey.txt`): `Shared/CHFP/hfp-protocol.h` is a copy of HackintoshFP's message
  protocol, which is modelled on RidgeKey's. Nothing else here comes from RidgeKey.
- **[HuaweiSMCGUI](https://github.com/brkbrlz16/HuaweiSMCGUI)** (same author): the page
  layout (`Pane/SettingsStyle.swift`), the way the pane sizes itself in System Settings, the
  sidebar icon setup and the icon's neutral gray tile.
- **Apple:** the fingerprint symbol is macOS's own `touchid` SF Symbol, drawn by the system
  at run time; nothing of Apple's is copied into this repository. The layout imitates
  Apple's own settings pages by eye.
- **[hack-touchid](https://github.com/hackintosh-user/hack-touchid)** by hackintosh-user:
  inspiration for the project as a whole. No code, design or files come from it.
- **People:** brkbrlz16 (project owner: direction, design decisions, all testing). Written
  with the help of AI: Claude (Anthropic) wrote most of the code; ChatGPT (OpenAI) helped
  fix CI build failures.

GPL-2.0-or-later, like HackintoshFP.
