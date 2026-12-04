#!/bin/zsh
# Build "Touch.app", install it in /Applications, and give it its toolbar icon.
#
#   ./build.sh               build and install
#   ./build.sh --no-install  build into ./build only
#   ./build.sh --uninstall   remove the app and its icon helper
#
# Needs only what ships with macOS, plus the Xcode Command Line Tools for the icon
# (swift, swiftc, Rez, SetFile). Without them the app is still built, with the default icon.
set -euo pipefail

here=${0:A:h}
name="Touch"
bundle_id="io.github.okjune.Touch"
build="$here/build"
app="$build/$name.app"
dest="/Applications/$name.app"
# The icon helper puts on the icon that matches Light/Dark Mode (see icon/watch_appearance.swift).
support="$HOME/Library/Application Support/$name"
label="$bundle_id.appearance"
agent="$HOME/Library/LaunchAgents/$label.plist"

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
osacompile -o "$app" "$here/src/Touch.applescript"

plist="$app/Contents/Info.plist"
plutil -replace CFBundleIdentifier -string "$bundle_id" "$plist"
plutil -replace CFBundleName -string "$name" "$plist"
plutil -replace CFBundleShortVersionString -string "2.2" "$plist"
plutil -replace LSUIElement -bool YES "$plist"   # no Dock icon while it runs
plutil -replace NSAppleEventsUsageDescription \
  -string "Touch asks Finder to create the file and System Events to start renaming it." "$plist"
codesign --force --sign - "$app" 2>/dev/null   # ad-hoc: signed for this Mac only

if [[ ${1:-} == --no-install ]]; then
  print "Built: $app"
  exit 0
fi

print "Installing to $dest"
stop_helper   # so it does not touch the app while it is replaced
rm -rf "$dest" "$support"
ditto "$app" "$dest"

if command -v swift >/dev/null && command -v swiftc >/dev/null && command -v Rez >/dev/null && command -v SetFile >/dev/null; then
  print "Drawing the toolbar icons"
  swift "$here/icon/make_icon.swift" "$build" >/dev/null
  mkdir -p "$support" "${agent:h}"
  # Turn each .icns into a ready-made "Icon\r" file (an 'icns' resource in the resource fork,
  # the way Finder's Get Info stores a custom icon), so the helper only has to copy it.
  # Rez cannot read from an absolute path, so it runs inside the build folder.
  for mode in light dark; do
    print -r -- "read 'icns' (-16455) \"$mode.icns\";" > "$build/$mode.r"
    (cd "$build" && Rez -append "$mode.r" -o "$support/$mode.icon")
    SetFile -a V "$support/$mode.icon"   # the copy inside the app must be hidden
  done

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
    <string>$support</string>
    <string>$dest</string>
  </array>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><true/>
  <key>StandardOutPath</key><string>$support/helper.log</string>
  <key>StandardErrorPath</key><string>$support/helper.log</string>
</dict>
</plist>
PLIST
  launchctl bootstrap "gui/$UID" "$agent"
  # The helper sets the icon as soon as it starts; wait for it.
  for i in {1..20}; do
    [[ -e "$dest/Icon"$'\r' ]] && break
    sleep 0.5
  done
  [[ -e "$dest/Icon"$'\r' ]] || print "The icon helper has not set the icon yet; see $support/helper.log"
else
  print "Xcode Command Line Tools not found: kept the default icon (xcode-select --install to get them)."
fi

rm -rf "$app"   # so Spotlight finds only the installed copy
print "Done. Hold ⌘ and drag $dest into the Finder toolbar (once; it stays there across updates)."
