#!/bin/sh
# UULA PDF — remove the Mac helper.
rm -rf "$HOME/Applications/UULA PDF.app" "$HOME/Library/Application Support/UULA PDF" \
       "$HOME/Library/Containers/com.microsoft.Powerpoint/Data/Library/Caches/UULA-PDF"
echo "✓ UULA PDF removed."
