#!/bin/sh
# UULA PDF — remove the Mac helper.
launchctl bootout "gui/$(id -u)/com.uula.pdf.agent" 2>/dev/null
rm -f "$HOME/Library/LaunchAgents/com.uula.pdf.agent.plist"
pkill -f "nc -l 127.0.0.1 47615" 2>/dev/null
rm -rf "$HOME/Applications/UULA PDF.app" "$HOME/Library/Application Support/UULA PDF" \
       "$HOME/Library/Containers/com.microsoft.Powerpoint/Data/Library/Caches/UULA-PDF"
echo "✓ UULA PDF removed."
