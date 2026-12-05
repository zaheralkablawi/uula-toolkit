#!/bin/sh
# UULA Toolkit — auto-update of the install file (ribbon buttons) on Mac.
# Installed by install-mac.command to ~/Library/Application Support/UULA Toolkit/ and run by launchd
# (com.uula.toolkit.update) at login and every 6 hours. It downloads the latest UULA-Toolkit.xml from the
# site and copies it to PowerPoint and Word only if it is valid and changed. Any failure keeps the current file.
URL="https://zaheralkablawi.github.io/uula-toolkit/UULA-Toolkit.xml"
ID="36f5f959-c945-487a-b5d3-c33d6c76f199"
DIR="$HOME/Library/Application Support/UULA Toolkit"
mkdir -p "$DIR"; TMP="$DIR/new.xml"; LOG="$DIR/update.log"
log() { echo "$(date '+%Y-%m-%d %H:%M') $*" >> "$LOG"; tail -n 50 "$LOG" > "$LOG.t" 2>/dev/null && mv -f "$LOG.t" "$LOG"; }
curl -fsSL --max-time 60 -o "$TMP" "$URL?t=$(date +%s)" || { log "no connection"; rm -f "$TMP"; exit 0; }
# valid = our add-in id, a complete file, and well-formed XML
if ! grep -q "<Id>$ID</Id>" "$TMP" || ! grep -q '</OfficeApp>' "$TMP" || { command -v xmllint >/dev/null && ! xmllint --noout "$TMP" 2>/dev/null; }; then
  log "invalid file, skipped"; rm -f "$TMP"; exit 0
fi
for app in Powerpoint Word; do
  d="$HOME/Library/Containers/com.microsoft.$app/Data/Documents/wef"
  [ -d "$d" ] || continue
  if ! cmp -s "$TMP" "$d/UULA-Toolkit.xml"; then
    cp -f "$TMP" "$d/UULA-Toolkit.xml.tmp" && mv -f "$d/UULA-Toolkit.xml.tmp" "$d/UULA-Toolkit.xml" \
      && log "$app updated to $(sed -n 's:.*<Version>\(.*\)</Version>.*:\1:p' "$TMP" | head -1)" || log "$app: could not write"
  fi
done
rm -f "$TMP"
