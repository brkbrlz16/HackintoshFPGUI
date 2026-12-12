# config.sh - every name this project goes by, in one place.
# Renaming the repo or the product later = edit this file (and the Swift BuildConfig it generates).
# Sourced by scripts/build.sh, scripts/build-pkg.sh and the CI workflow.

PROJECT_NAME="HackintoshFPGUI"                 # repo, package and folder name
VERSION="0.1.10"
NEEDS_INFRA="0.14.1"                           # HackintoshFP (the service) this GUI expects

# The System Settings pane
PANE_TITLE="Fingerprint & Password"            # sidebar label and window title
PANE_BUNDLE="FingerprintPassword"              # -> /Library/PreferencePanes/$PANE_BUNDLE.prefPane
PANE_EXEC="FingerprintPane"
PANE_ID="org.hackintoshfp.pane"
PANE_CLASS="HFPFingerprintPane"                # NSPrincipalClass (an @objc name in Pane/FingerprintPane.swift)

# The administrator-request panel (a small background app per login session)
PROMPT_NAME="HFPPrompt"                        # -> $GUI_SUPPORT/$PROMPT_NAME.app
PROMPT_EXEC="hfp-prompt"
PROMPT_ID="org.hackintoshfp.prompt"            # bundle id and LaunchAgent label

PKG_ID="org.hackintoshfp.gui"
HELP_URL="https://github.com/brkbrlz16/HackintoshFPGUI"   # the pane's "?" button
GUI_SUPPORT="/Library/Application Support/$PROJECT_NAME"

MIN_MACOS="13.0"
ARCHS="x86_64"                                 # Intel only (Hackintosh). For a real Apple Silicon Mac: "x86_64 arm64"
