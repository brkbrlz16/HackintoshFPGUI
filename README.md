# HackintoshFPGUI

The **Fingerprint & Password** settings pane and the fingerprint panel for
**[HackintoshFP](https://github.com/brkbrlz16/HackintoshFP)**, which brings the Huawei MateBook 16's Goodix 27c6:5125
fingerprint sensor to macOS.

![The Fingerprint & Password pane in System Settings](docs/screenshot.png)

This is only the interface. It needs **HackintoshFP 0.14.16 or later**, which does the actual work.

## The settings pane

You'll find **Fingerprint & Password** at the bottom of the System Settings sidebar. There you can:

- **Manage your fingerprints:** add, rename and delete them. Touch the sensor and the finger it recognizes lights up.
- **Choose what to use your fingerprint for:**
  - Unlocking your Mac
  - Waking your Mac from sleep
  - Autofilling passwords, where macOS asks for your login password, such as in the Passwords app
  - Approving administrator requests
  - Using sudo in Terminal
  - Showing a message on the lock screen
- **Recalibrate the sensor** if your fingerprints aren't recognized reliably.
- **Change your login password** and update the stored copy.
- **Uninstall everything.**

Every switch is off on a new install. After your first fingerprint, the pane asks what you want to use it for. It also
tells you when something needs your attention, such as a missing permission or an outdated password.

## The fingerprint panel

When an app needs an administrator, when you use `sudo`, or when macOS asks for your login password, a panel shows who
is asking and waits for your finger. **Use Password...** takes you back to typing your password.

## Install

1. Install [HackintoshFP](https://github.com/brkbrlz16/HackintoshFP#install) first, and read what it does before you
   install it.
2. Under **Actions**, open the latest successful run and download `HackintoshFPGUI-pkg` (you need to be signed in to
   GitHub).
3. Unzip it and open the package. It isn't signed, so macOS blocks it at first: go to **System Settings > Privacy &
   Security** and click **Open Anyway**.
4. Quit and reopen System Settings, then open **Fingerprint & Password**.

## Uninstall

**Uninstall...** at the bottom of the pane, or `sudo hfp-uninstall`, removes both this and HackintoshFP, including
your fingerprints.

To remove only the pane and the panel:

```sh
sudo "/Library/Application Support/HackintoshFPGUI/uninstall.sh"
```

## Building

On an Intel Mac with Xcode installed (the command line tools alone aren't enough):

```sh
make pkg
```

See [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md) for how the project is laid out, and [CHANGELOG.md](CHANGELOG.md) for
what changed in each version.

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
