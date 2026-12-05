#!/bin/sh
# UULA PDF — exports PowerPoint to PDF the UULA way. Double-click once.
# Makes "UULA PDF.app" in your Applications folder (in your home folder) and opens it once.
cd "$(dirname "$0")"
APP="$HOME/Applications/UULA PDF.app"
mkdir -p "$HOME/Applications"
rm -rf "$APP"
if ! /usr/bin/osacompile -o "$APP" "UULA PDF.applescript"; then
  echo "X  Microsoft PowerPoint must be installed."; exit 1
fi
cp -f core.js "$APP/Contents/Resources/"
# the app's icon (an applet with "on open" is a droplet: osacompile names its icon droplet.icns, so both names get the new icon)
if [ -f icon.png ]; then
  R="$APP/Contents/Resources"; T="$(mktemp -d)/u.iconset"; mkdir -p "$T"
  for z in 16 32 128 256 512; do
    /usr/bin/sips -z $z $z icon.png --out "$T/icon_${z}x${z}.png" >/dev/null 2>&1
    /usr/bin/sips -z $((z*2)) $((z*2)) icon.png --out "$T/icon_${z}x${z}@2x.png" >/dev/null 2>&1
  done
  /usr/bin/iconutil -c icns "$T" -o "$R/uula.icns" 2>/dev/null || /usr/bin/sips -s format icns icon.png --out "$R/uula.icns" >/dev/null 2>&1
  if [ -f "$R/uula.icns" ]; then
    cp -f "$R/uula.icns" "$R/applet.icns"; cp -f "$R/uula.icns" "$R/droplet.icns"
    rm -f "$R/Assets.car"
    /usr/libexec/PlistBuddy -c "Delete :CFBundleIconName" "$APP/Contents/Info.plist" 2>/dev/null
    /usr/libexec/PlistBuddy -c "Set :CFBundleIconFile uula" "$APP/Contents/Info.plist" 2>/dev/null || \
      /usr/libexec/PlistBuddy -c "Add :CFBundleIconFile string uula" "$APP/Contents/Info.plist"
  else
    echo "!  The icon could not be made (the app works with the default icon)."
  fi
fi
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
touch "$APP"
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$APP"
# an older test version installed an always-on agent: remove it
launchctl bootout "gui/$(id -u)/com.uula.pdf.agent" 2>/dev/null
rm -f "$HOME/Library/LaunchAgents/com.uula.pdf.agent.plist"
pkill -f "nc -l 127.0.0.1 47615" 2>/dev/null
# the Dock and Finder keep the old icon in a cache: refresh them
killall Dock 2>/dev/null; killall Finder 2>/dev/null
echo "✓ UULA PDF installed: $APP"
open "$APP"
