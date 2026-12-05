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
# an older test version installed an always-on agent: remove it
launchctl bootout "gui/$(id -u)/com.uula.pdf.agent" 2>/dev/null
rm -f "$HOME/Library/LaunchAgents/com.uula.pdf.agent.plist"
pkill -f "nc -l 127.0.0.1 47615" 2>/dev/null
echo "✓ UULA PDF installed: $APP"
open "$APP"
