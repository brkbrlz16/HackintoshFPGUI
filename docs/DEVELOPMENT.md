# Development notes

## Building

macOS with Xcode installed (`actool`, for the sidebar icon, isn't in the command line tools):

```sh
make        # build/FingerprintPassword.prefPane and build/HFPPrompt.app (Intel; ARCHS in config.sh)
make pkg    # build/HackintoshFPGUI-<version>.pkg
```
CI (`.github/workflows/build.yml`, runner `macos-26-intel`) builds both, loads
the pane the way System Settings does, starts the panel app, and installs and
uninstalls the package.

## Files

| Path | What |
|---|---|
| `config.sh` | names and versions |
| `Shared/CHFP/` | `hfp-protocol.h` (a copy from HackintoshFP; `scripts/sync-protocol.sh` refreshes it) and `hfp_client.c`, the XPC bridge |
| `Shared/*.swift` | the Swift client and the fingerprint drawings |
| `Pane/` | the System Settings pane (SwiftUI in an `NSPreferencePane`) |
| `Prompt/` | the administrator-request panel app |
| `Resources/` | the sidebar icon (SVG source + iconset) |
| `launchd/`, `pkg/`, `scripts/` | LaunchAgent, installer scripts, build scripts |

## Renaming

Every name lives in **`config.sh`**: the project/package name, the pane's title,
bundle file names, bundle identifiers, the LaunchAgent label and the install
folder. The build scripts, the Info.plists, the installer scripts and a
generated `BuildConfig.swift` all read it. The only other place is the
`@objc(HFPFingerprintPane)` name in `Pane/FingerprintPane.swift`, which must
match `PANE_CLASS`. Renaming the GitHub repo itself needs no change here.

The **?** button in the pane opens this repository (`HELP_URL` in `config.sh`).

## How the pane fits into System Settings

The page layout and the sidebar icon follow HuaweiSMCGUI, where they're proven on Tahoe:

- System Settings sizes an old-style pane once, when it loads. So the page is
  660 pt wide, its height is measured before System Settings reads it, and
  every row is always present so the height never changes.
- The sidebar icon is an asset-catalog image (`SidebarIcon`) with the tile
  centred and a 10% margin all round. The sidebar label starts with a
  four-per-em space (U+2005, as HuaweiSMC's) for the gap between icon and name,
  then a word joiner (U+2060), and the name's spaces are no-break spaces: the
  label can't wrap onto a second line.

## The fingerprint artwork

The fingerprint symbol in the pane and the panel is macOS's own `touchid` SF Symbol, drawn by the system at run time.
The enrollment drawing and the sidebar icon are this project's own artwork. The icon (`Resources/PaneIcon.svg`) is the
enrollment drawing with every other ring, so it stays readable at sidebar size, in white on HuaweiSMCGUI's neutral
gray tile.

## The panel

- It has no Cancel button, because macOS doesn't let it end a request. **Use Password...** (or Esc) continues to
  macOS's own password dialog, where Cancel ends the request.
- For sudo, Use Password... goes back to the password prompt in Terminal.
- For autofill, the panel never takes the focus, so the password can be typed into the field that asked for it.
- Without this app, the service shows its own small notice for administrator requests instead.
