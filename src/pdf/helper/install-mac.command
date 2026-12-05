#!/bin/sh
# UULA PDF — the Mac helper of the PDF tool (UULA Toolkit). Double-click once.
# Makes "UULA PDF.app" in your Applications folder (in your home folder) and opens it once.
cd "$(dirname "$0")"
APP="$HOME/Applications/UULA PDF.app"
mkdir -p "$HOME/Applications"
rm -rf "$APP"
if ! /usr/bin/osacompile -o "$APP" "UULA PDF.applescript"; then
  echo "X  Microsoft PowerPoint must be installed."; exit 1
fi
cp -f core.js "$APP/Contents/Resources/"
P="$APP/Contents/Info.plist"
PB=/usr/libexec/PlistBuddy
$PB -c "Set :CFBundleIdentifier com.uula.pdf" "$P" 2>/dev/null || $PB -c "Add :CFBundleIdentifier string com.uula.pdf" "$P"
$PB -c "Delete :CFBundleURLTypes" "$P" 2>/dev/null
$PB -c "Add :CFBundleURLTypes array" -c "Add :CFBundleURLTypes:0 dict" -c "Add :CFBundleURLTypes:0:CFBundleURLName string UULA PDF" \
    -c "Add :CFBundleURLTypes:0:CFBundleURLSchemes array" -c "Add :CFBundleURLTypes:0:CFBundleURLSchemes:0 string uulapdf" "$P"
$PB -c "Set :NSAppleEventsUsageDescription UULA PDF uses PowerPoint to make the PDF." "$P" 2>/dev/null || \
  $PB -c "Add :NSAppleEventsUsageDescription string UULA PDF uses PowerPoint to make the PDF." "$P"
/usr/bin/codesign --force --deep -s - "$APP" 2>/dev/null
/usr/bin/xattr -dr com.apple.quarantine "$APP" 2>/dev/null
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$APP"
# the agent: always running, so the PDF tool's button reaches UULA PDF directly (no browser)
SUP="$HOME/Library/Application Support/UULA PDF"
mkdir -p "$SUP" "$HOME/Library/LaunchAgents"
cp -f agent.sh "$SUP/agent.sh"; chmod +x "$SUP/agent.sh"
PL="$HOME/Library/LaunchAgents/com.uula.pdf.agent.plist"
cat > "$PL" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>Label</key><string>com.uula.pdf.agent</string>
  <key>ProgramArguments</key><array><string>/bin/bash</string><string>$SUP/agent.sh</string></array>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><true/>
</dict></plist>
PLIST
launchctl bootout "gui/$(id -u)/com.uula.pdf.agent" 2>/dev/null
pkill -f "nc -l 127.0.0.1 47615" 2>/dev/null
launchctl bootstrap "gui/$(id -u)" "$PL" 2>/dev/null || launchctl load -w "$PL"
echo "✓ UULA PDF installed: $APP"
open "$APP"
