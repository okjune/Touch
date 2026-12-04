#!/bin/zsh
# Build "Touch.app" from source.
#
#   ./build.sh               build and install in /Applications
#   ./build.sh --release     build dist/Touch.zip, the file attached to a GitHub release
#   ./build.sh --uninstall   remove the app and its icon helper
#
# Needs the Xcode Command Line Tools (swiftc, lipo). People who only want to use Touch don't
# need them: install.sh downloads the ready-made app.
set -euo pipefail

here=${0:A:h}
name="Touch"
version="2.3"
bundle_id="io.github.okjune.Touch"
label="$bundle_id.appearance"
build="$here/build"
app="$build/$name.app"
dest="/Applications/$name.app"

if [[ ${1:-} == --uninstall ]]; then
  if [[ -x $dest/Contents/Resources/setup.sh ]]; then
    "$dest/Contents/Resources/setup.sh" --uninstall
  else   # version 2.2 and earlier
    launchctl bootout "gui/$UID/$label" 2>/dev/null || true
    rm -f "$HOME/Library/LaunchAgents/$label.plist"
    rm -rf "$HOME/Library/Application Support/$name" "$dest"
    print "Touch is uninstalled. Hold ⌘ and drag its button out of the Finder toolbar."
  fi
  exit 0
fi

for tool in swiftc lipo; do
  command -v $tool >/dev/null || { print "$tool not found: install the Xcode Command Line Tools (xcode-select --install)"; exit 1 }
done

rm -rf "$build"
mkdir -p "$build"

print "Compiling $name.app $version"
osacompile -o "$app" "$here/src/Touch.applescript"
plist="$app/Contents/Info.plist"
plutil -replace CFBundleIdentifier -string "$bundle_id" "$plist"
plutil -replace CFBundleName -string "$name" "$plist"
plutil -replace CFBundleShortVersionString -string "$version" "$plist"
plutil -replace LSUIElement -bool YES "$plist"   # no Dock icon while it runs
plutil -replace NSAppleEventsUsageDescription \
  -string "Touch asks Finder to create the file and System Events to start renaming it." "$plist"
install -m 755 "$here/src/setup.sh" "$app/Contents/Resources/setup.sh"

# The helper draws the toolbar icons when it starts and switches them with Light/Dark Mode.
print "Compiling the icon helper"
mkdir -p "$app/Contents/Helpers"
for arch in arm64 x86_64; do
  swiftc -O -target $arch-apple-macos11 -o "$build/watch_appearance-$arch" "$here/icon/watch_appearance.swift"
done
lipo -create -output "$app/Contents/Helpers/watch_appearance" "$build"/watch_appearance-{arm64,x86_64}

# Sign with the self-signed "June" certificate from the keychain, so macOS knows each new version
# as the same app and keeps its permissions (Automation, Accessibility) across updates.
# It is not an Apple Developer ID, so the app is not notarized: a copy downloaded with a browser
# needs "Open Anyway" once. Without the certificate (someone else building it), sign ad hoc.
identity=${TOUCH_SIGN_IDENTITY:-June}
if ! security find-identity -p codesigning | grep -qF "\"$identity\""; then
  [[ ${1:-} == --release ]] && { print "No \"$identity\" signing certificate in the keychain: releases must be signed with it."; exit 1 }
  print "No \"$identity\" signing certificate in the keychain: signing ad hoc (permissions reset with every build)"
  identity=-
fi
codesign --force --sign "$identity" "$app/Contents/Helpers/watch_appearance"
codesign --force --sign "$identity" "$app"

if [[ ${1:-} == --release ]]; then
  mkdir -p "$here/dist"
  rm -f "$here/dist/$name.zip"
  ditto -c -k --norsrc --noextattr --noqtn --keepParent "$app" "$here/dist/$name.zip"
  rm -rf "$app"   # so Spotlight finds only the installed copy
  print "Built: dist/$name.zip"
  exit 0
fi

print "Installing to $dest"
launchctl bootout "gui/$UID/$label" 2>/dev/null || true   # so it does not touch the app while it is replaced
rm -rf "$dest"
ditto "$app" "$dest"
rm -rf "$app"   # so Spotlight finds only the installed copy
"$dest/Contents/Resources/setup.sh"
print "Done. Hold ⌘ and drag $dest into the Finder toolbar (once; it stays there across updates)."
