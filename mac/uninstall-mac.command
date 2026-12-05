#!/bin/sh
# UULA Toolkit — remove from Mac (the add-in and its auto-update).
AG="$HOME/Library/LaunchAgents/com.uula.toolkit.update.plist"
launchctl bootout "gui/$(id -u)" "$AG" 2>/dev/null; launchctl unload "$AG" 2>/dev/null
rm -f "$AG"; rm -rf "$HOME/Library/Application Support/UULA Toolkit"
for app in Powerpoint Word; do rm -f "$HOME/Library/Containers/com.microsoft.$app/Data/Documents/wef/UULA-Toolkit.xml"; done
echo "UULA Toolkit was removed. Restart PowerPoint and Word."
