#!/bin/sh
# UULA Toolkit — install on Mac (PowerPoint and Word). Double-click, then restart PowerPoint and Word.
# Also installs the auto-update: the ribbon buttons update by themselves (at login and every 6 hours), no new install needed.
cd "$(dirname "$0")"
for app in Powerpoint Word; do
  d="$HOME/Library/Containers/com.microsoft.$app/Data/Documents/wef"
  mkdir -p "$d" && cp -f UULA-Toolkit.xml "$d/UULA-Toolkit.xml" && echo "✓ $app"
done
DIR="$HOME/Library/Application Support/UULA Toolkit"
AG="$HOME/Library/LaunchAgents/com.uula.toolkit.update.plist"
mkdir -p "$DIR" "$HOME/Library/LaunchAgents"
cp -f update-mac.sh "$DIR/update.sh" && chmod +x "$DIR/update.sh"
cat > "$AG" <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>Label</key><string>com.uula.toolkit.update</string>
  <key>ProgramArguments</key><array><string>/bin/sh</string><string>$DIR/update.sh</string></array>
  <key>RunAtLoad</key><true/>
  <key>StartInterval</key><integer>21600</integer>
  <key>StandardErrorPath</key><string>/dev/null</string>
  <key>StandardOutPath</key><string>/dev/null</string>
</dict></plist>
PL
launchctl bootout "gui/$(id -u)" "$AG" 2>/dev/null; launchctl unload "$AG" 2>/dev/null
launchctl bootstrap "gui/$(id -u)" "$AG" 2>/dev/null || launchctl load -w "$AG" 2>/dev/null
echo "✓ auto-update"
echo "UULA Toolkit installed. Restart PowerPoint and Word — the button is on the UULA Toolkit tab."
