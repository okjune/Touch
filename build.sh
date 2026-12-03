#!/bin/zsh
# Build "New Text File.app", give it its toolbar icon, and install it in /Applications.
#
#   ./build.sh            build and install
#   ./build.sh --no-install   build into ./build only
#
# Needs only what ships with macOS, plus the Xcode Command Line Tools for the icon
# (swift, Rez, SetFile). Without them the app is still built, with the default icon.
set -euo pipefail

here=${0:A:h}
name="New Text File"
bundle_id="io.github.okjune.NewTextFile"
build="$here/build"
app="$build/$name.app"
dest="/Applications/$name.app"

rm -rf "$build"
mkdir -p "$build"

print "Compiling $name.app"
osacompile -o "$app" "$here/src/NewTextFile.applescript"

plist="$app/Contents/Info.plist"
plutil -replace CFBundleIdentifier -string "$bundle_id" "$plist"
plutil -replace CFBundleName -string "$name" "$plist"
plutil -replace CFBundleShortVersionString -string "1.0" "$plist"
plutil -replace LSUIElement -bool YES "$plist"   # no Dock icon while it runs
plutil -replace NSAppleEventsUsageDescription \
  -string "New Text File asks Finder to create the file and System Events to start renaming it." "$plist"
codesign --force --sign - "$app" 2>/dev/null   # ad-hoc: signed for this Mac only

if [[ ${1:-} == --no-install ]]; then
  print "Built: $app"
  exit 0
fi

print "Installing to $dest"
if [[ -e $dest ]]; then
  rm -rf "$dest"
fi
ditto "$app" "$dest"

if command -v swift >/dev/null && command -v Rez >/dev/null && command -v SetFile >/dev/null; then
  print "Drawing the toolbar icon"
  swift "$here/icon/make_icon.swift" "$build/AppIcon.icns" >/dev/null
  "$here/icon/apply_icon.sh" "$build/AppIcon.icns" "$dest"
else
  print "Xcode Command Line Tools not found: kept the default icon (xcode-select --install to get them)."
fi

print "Done. Hold ⌘ and drag $dest into the Finder toolbar."
