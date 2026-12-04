#!/bin/zsh
# Ships inside Touch.app (Contents/Resources/setup.sh) and sets up the app it is in.
#
#   setup.sh              start the icon helper, which switches the toolbar icon with Light/Dark Mode
#   setup.sh --check      exit 0 if the helper is set up for this copy of the app
#   setup.sh --uninstall  stop the helper and delete the app
#
# Run by install.sh, by build.sh, and by the app itself the first time it is opened.
set -euo pipefail

app=${0:A:h:h:h}   # .../Touch.app
label="io.github.okjune.Touch.appearance"
agent="$HOME/Library/LaunchAgents/$label.plist"
helper="$app/Contents/Helpers/watch_appearance"
log="$HOME/Library/Logs/Touch.log"

stop_helper() {
  launchctl bootout "gui/$UID/$label" 2>/dev/null || true
  # bootout returns before the helper is fully gone; bootstrap fails until it is.
  for i in {1..20}; do
    launchctl print "gui/$UID/$label" >/dev/null 2>&1 || return 0
    sleep 0.25
  done
}

case ${1:-} in
  --check)
    [[ -f $agent ]] && grep -qF "<string>$helper</string>" "$agent"
    exit
    ;;
  --uninstall)
    stop_helper
    rm -f "$agent" "$log"
    rm -rf "$HOME/Library/Application Support/Touch"   # left by version 2.2 and earlier
    rm -rf "$app"
    print "Touch is uninstalled. Hold ⌘ and drag its button out of the Finder toolbar."
    exit
    ;;
esac

# Downloaded with a browser, the app is quarantined. The user has opened it, so lift the
# quarantine from the helper inside too; otherwise launchd's start of it may be blocked.
xattr -dr com.apple.quarantine "$app" 2>/dev/null || true

stop_helper
rm -rf "$HOME/Library/Application Support/Touch"   # helper and icons of version 2.2 and earlier
mkdir -p "${agent:h}" "${log:h}"
cat > "$agent" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>$label</string>
  <key>ProgramArguments</key>
  <array>
    <string>$helper</string>
    <string>$app</string>
  </array>
  <key>RunAtLoad</key><true/>
  <!-- Restart after a crash, but not after the helper quits because the app is gone. -->
  <key>KeepAlive</key><dict><key>SuccessfulExit</key><false/></dict>
  <key>StandardOutPath</key><string>$log</string>
  <key>StandardErrorPath</key><string>$log</string>
</dict>
</plist>
PLIST
launchctl bootstrap "gui/$UID" "$agent"

# The helper puts the icon on as soon as it starts; wait for it.
for i in {1..20}; do
  [[ -e "$app/Icon"$'\r' ]] && exit 0
  sleep 0.25
done
print "The icon helper has not set the icon yet; see $log" >&2
