#!/bin/zsh
# Install (or update) Touch with one line in Terminal:
#
#   curl -fsSL https://raw.githubusercontent.com/okjune/Touch/main/install.sh | zsh
#
# Downloads the ready-made app from the latest GitHub release, puts it in Applications,
# starts its icon helper, and shows it in Finder so you can drag it into the toolbar.
# Nothing is compiled, so the Xcode tools are not needed.
set -euo pipefail

url=${TOUCH_ZIP_URL:-https://github.com/okjune/Touch/releases/latest/download/Touch.zip}
label="io.github.okjune.Touch.appearance"

# /Applications if you can write there (admin accounts), otherwise ~/Applications.
if [[ -w /Applications ]]; then
  dest="/Applications/Touch.app"
else
  dest="$HOME/Applications/Touch.app"
  mkdir -p "${dest:h}"
fi

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

print "Downloading Touch"
curl -fsSL "$url" -o "$tmp/Touch.zip"
ditto -x -k "$tmp/Touch.zip" "$tmp"
[[ -x $tmp/Touch.app/Contents/Resources/setup.sh ]] || { print "The download does not contain Touch.app." >&2; exit 1 }

print "Installing to $dest"
launchctl bootout "gui/$UID/$label" 2>/dev/null || true   # so it does not touch the app while it is replaced
rm -rf "$dest"
ditto "$tmp/Touch.app" "$dest"
"$dest/Contents/Resources/setup.sh"

open -R "$dest"   # a Finder window with Touch selected
print
print "Done. In the Finder window that just opened, hold ⌘ (Command) and drag Touch into the toolbar."
print "The first click asks for two permissions: to control Finder, and Accessibility (to start renaming the file)."
