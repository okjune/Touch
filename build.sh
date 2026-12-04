#!/bin/zsh
# Build "New Text File.app", install it in /Applications, and give it its toolbar icon.
#
#   ./build.sh               build and install
#   ./build.sh --no-install  build into ./build only
#   ./build.sh --uninstall   remove the app and its icon helper
#
# Needs only what ships with macOS, plus the Xcode Command Line Tools for the icon
# (swift, swiftc, Rez, SetFile). Without them the app is still built, with the default icon.
set -euo pipefail

here=${0:A:h}
name="New Text File"
bundle_id="io.github.okjune.NewTextFile"
build="$here/build"
app="$build/$name.app"
dest="/Applications/$name.app"
# The icon helper switches the icon with Light/Dark Mode by swapping $dest with a spare copy
# that has the other icon (see icon/watch_appearance.swift).
support="$HOME/Library/Application Support/$name"
spare="$support/spare.noindex/$name.app"   # .noindex: kept out of Spotlight
label="$bundle_id.appearance"
agent="$HOME/Library/LaunchAgents/$label.plist"
marker="$bundle_id.icon"   # xattr saying which icon a copy has

stop_helper() { launchctl bootout "gui/$UID/$label" 2>/dev/null || true }

if [[ ${1:-} == --uninstall ]]; then
  stop_helper
  rm -f "$agent"
  rm -rf "$support" "$dest"
  print "Removed $dest and its icon helper. Hold ⌘ and drag the button out of the Finder toolbar."
  exit 0
fi

rm -rf "$build"
mkdir -p "$build"

print "Compiling $name.app"
osacompile -o "$app" "$here/src/NewTextFile.applescript"

plist="$app/Contents/Info.plist"
plutil -replace CFBundleIdentifier -string "$bundle_id" "$plist"
plutil -replace CFBundleName -string "$name" "$plist"
plutil -replace CFBundleShortVersionString -string "1.2" "$plist"
plutil -replace LSUIElement -bool YES "$plist"   # no Dock icon while it runs
plutil -replace NSAppleEventsUsageDescription \
  -string "New Text File asks Finder to create the file and System Events to start renaming it." "$plist"
codesign --force --sign - "$app" 2>/dev/null   # ad-hoc: signed for this Mac only

if [[ ${1:-} == --no-install ]]; then
  print "Built: $app"
  exit 0
fi

print "Installing to $dest"
stop_helper   # so it does not swap the app while it is replaced
rm -rf "$dest" "$support"
ditto "$app" "$dest"

if command -v swift >/dev/null && command -v swiftc >/dev/null && command -v Rez >/dev/null && command -v SetFile >/dev/null; then
  print "Drawing the toolbar icons"
  swift "$here/icon/make_icon.swift" "$build" >/dev/null
  mkdir -p "${spare:h}" "${agent:h}"
  ditto "$app" "$spare"
  "$here/icon/apply_icon.sh" "$build/light.icns" "$dest" >/dev/null
  "$here/icon/apply_icon.sh" "$build/dark.icns" "$spare" >/dev/null
  xattr -w "$marker" light "$dest"
  xattr -w "$marker" dark "$spare"

  print "Starting the icon helper (switches the icon with Light/Dark Mode)"
  swiftc -O -o "$support/watch_appearance" "$here/icon/watch_appearance.swift"
  cat > "$agent" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>$label</string>
  <key>ProgramArguments</key>
  <array>
    <string>$support/watch_appearance</string>
    <string>$dest</string>
    <string>$spare</string>
  </array>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><true/>
  <key>StandardOutPath</key><string>$support/helper.log</string>
  <key>StandardErrorPath</key><string>$support/helper.log</string>
</dict>
</plist>
PLIST
  launchctl bootstrap "gui/$UID" "$agent"
  sleep 1
  launchctl print "gui/$UID/$label" | grep -q "state = running" ||
    print "The icon helper did not start; see $support/helper.log"
else
  print "Xcode Command Line Tools not found: kept the default icon (xcode-select --install to get them)."
fi

rm -rf "$app"   # the installed copy is the only one Spotlight should find
print "Done. Hold ⌘ and drag $dest into the Finder toolbar (once; it stays there across updates)."
