#!/bin/zsh
# Usage: ./apply_icon.sh <icon.icns> [app path]
# Sets the .icns as the app's custom icon, byte for byte, the same as dropping it onto the
# icon in Finder's Get Info window. Contents/ is not touched, so the code signature and
# granted permissions stay valid.
set -euo pipefail
icns=${1:?usage: apply_icon.sh <icon.icns> [app path]}
app=${2:-"/Applications/Touch.app"}
iconfile="$app/Icon"$'\r'

# Build the new Icon file first, so the app is without a custom icon only for a moment.
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
# Rez cannot read from an absolute path here, so work next to a copy.
cp "$icns" "$tmp/icon.icns"
print -r -- "read 'icns' (-16455) \"icon.icns\";" > "$tmp/icon.r"
(cd "$tmp" && Rez -append icon.r -o "$tmp/Icon")

# Finder re-reads a custom icon only after it has seen the app without one, so take the old
# icon off, wait a moment (0.05 s is too short for Finder to notice, 0.2 s was enough), and
# put the new one on.
SetFile -a c "$app"
rm -f "$iconfile"
touch "$app"
sleep 0.3
mv "$tmp/Icon" "$iconfile"
SetFile -a V "$iconfile"   # hide the Icon file
SetFile -a C "$app"        # use the custom icon
touch "$app"
print "Icon set: $app"
