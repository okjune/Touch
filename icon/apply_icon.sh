#!/bin/zsh
# Usage: ./apply_icon.sh [icon.icns] [app path]
# Sets the .icns as the app's custom icon, byte for byte (Dark Mode variant included),
# the same as dropping it onto the icon in Finder's Get Info window.
# Contents/ is not touched, so the code signature and granted permissions stay valid.
set -euo pipefail
here=${0:A:h}
icns=${1:-$here/../build/AppIcon.icns}
app=${2:-"/Applications/New Text File.app"}
iconfile="$app/Icon"$'\r'

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
# Rez cannot read from an absolute path here, so work next to a copy.
cp "$icns" "$tmp/icon.icns"
print -r -- "read 'icns' (-16455) \"icon.icns\";" > "$tmp/icon.r"

# Turn the custom icon off first so Finder lets go of any cached icon.
SetFile -a c "$app"
rm -f "$iconfile"
sleep 1

(cd "$tmp" && Rez -append icon.r -o "$iconfile")
SetFile -a V "$iconfile"   # hide the Icon file
SetFile -a C "$app"        # use the custom icon
touch "$app"
print "Icon set: $app"
