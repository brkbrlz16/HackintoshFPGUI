#!/bin/bash
# build-pkg.sh - build/<PROJECT_NAME>-<VERSION>.pkg: the pane + the prompt panel app
#   /Library/PreferencePanes/<PANE_BUNDLE>.prefPane
#   <GUI_SUPPORT>/<PROMPT_NAME>.app and uninstall.sh
#   /Library/LaunchAgents/<PROMPT_ID>.plist
set -euo pipefail
cd "$(dirname "$0")/.."
source ./config.sh
[ -d "build/$PANE_BUNDLE.prefPane" ] || bash scripts/build.sh

subst() {   # template -> file; @NAME@ becomes the value from config.sh
  sed -e "s|@PROJECT_NAME@|$PROJECT_NAME|g" -e "s|@VERSION@|$VERSION|g" \
      -e "s|@NEEDS_INFRA@|$NEEDS_INFRA|g" -e "s|@PANE_BUNDLE@|$PANE_BUNDLE|g" \
      -e "s|@PROMPT_NAME@|$PROMPT_NAME|g" -e "s|@PROMPT_EXEC@|$PROMPT_EXEC|g" \
      -e "s|@PROMPT_ID@|$PROMPT_ID|g" -e "s|@PKG_ID@|$PKG_ID|g" \
      -e "s|@GUI_SUPPORT@|$GUI_SUPPORT|g" "$1" > "$2"
}

R=build/pkgroot
S=build/pkgscripts
rm -rf build/pkgroot build/pkgscripts
mkdir -p "$R/Library/PreferencePanes" "$R$GUI_SUPPORT" "$R/Library/LaunchAgents" "$S"
cp -R "build/$PANE_BUNDLE.prefPane" "$R/Library/PreferencePanes/"
cp -R "build/$PROMPT_NAME.app" "$R$GUI_SUPPORT/"
subst launchd/prompt.plist.in "$R/Library/LaunchAgents/$PROMPT_ID.plist"
plutil -lint "$R/Library/LaunchAgents/$PROMPT_ID.plist"
chmod 644 "$R/Library/LaunchAgents/$PROMPT_ID.plist"
subst scripts/uninstall.sh.in "$R$GUI_SUPPORT/uninstall.sh"
chmod 755 "$R$GUI_SUPPORT/uninstall.sh"
subst pkg/preinstall.in "$S/preinstall"
subst pkg/postinstall.in "$S/postinstall"
chmod 755 "$S/preinstall" "$S/postinstall"

# Bundles must land where the package says. Otherwise Installer "relocates" an update to any
# other copy of the same bundle id it finds on the disk (e.g. this build folder) and the pane
# never reaches /Library/PreferencePanes.
C=build/components.plist
pkgbuild --analyze --root "$R" "$C"
n=0
while plutil -extract "$n" xml1 -o /dev/null "$C" 2>/dev/null; do
  plutil -replace "$n.BundleIsRelocatable" -bool NO "$C"
  plutil -replace "$n.BundleOverwriteAction" -string upgrade "$C"
  n=$((n + 1))
done
echo "components: $n (none relocatable)"

OUT="build/$PROJECT_NAME-$VERSION.pkg"
pkgbuild --root "$R" --component-plist "$C" --scripts "$S" --identifier "$PKG_ID" \
         --version "$VERSION" --install-location / --ownership recommended "$OUT"
echo "==> $OUT"
