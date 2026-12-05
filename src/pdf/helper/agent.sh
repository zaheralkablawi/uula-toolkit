#!/bin/bash
# UULA PDF agent - always running (LaunchAgent com.uula.pdf.agent). Answers the PDF tool on 127.0.0.1:47615:
#   GET /export?file=…&ppi=…&t=…  → opens UULA PDF with that export (only from the Toolkit's site)
#   anything else                 → the progress of the current export (progress.json)
D="$HOME/Library/Application Support/UULA PDF"
mkdir -p "$D"
F="$D/agent.fifo"
while :; do
  rm -f "$F"; mkfifo "$F" 2>/dev/null || { sleep 5; continue; }
  cat "$F" | /usr/bin/nc -l 127.0.0.1 47615 2>/dev/null | {
    IFS= read -r req; req=${req%$'\r'}
    origin=""
    while IFS= read -r -t 2 h; do
      h=${h%$'\r'}; [ -z "$h" ] && break
      case "$h" in [Oo]rigin:*) origin=${h#*: };; esac
    done
    p=${req#* }; p=${p%% *}
    case "$p" in
      /export\?*)
        if [ "$origin" = "https://zaheralkablawi.github.io" ] || [ "$origin" = "null" ]; then
          /usr/bin/open "uulapdf://export?${p#/export?}"; B='{"ok":true}'
        else B='{"ok":false}'; fi ;;
      *) B=$(cat "$D/progress.json" 2>/dev/null); [ -n "$B" ] || B='{}' ;;
    esac
    printf 'HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nAccess-Control-Allow-Origin: *\r\nAccess-Control-Allow-Private-Network: true\r\nCache-Control: no-store\r\nContent-Length: %s\r\nConnection: close\r\n\r\n%s' "${#B}" "$B" > "$F"
  }
  sleep 0.05
done
