#!/bin/sh
# UULA PDF - a tiny progress server for the PDF tool: every request to 127.0.0.1:47615 gets progress.json.
# Runs only during an export (while serve.on exists).
D="$HOME/Library/Application Support/UULA PDF"
while [ -f "$D/serve.on" ]; do
  B=$(cat "$D/progress.json" 2>/dev/null); [ -n "$B" ] || B='{}'
  printf 'HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nAccess-Control-Allow-Origin: *\r\nAccess-Control-Allow-Private-Network: true\r\nCache-Control: no-store\r\nContent-Length: %s\r\nConnection: close\r\n\r\n%s' "${#B}" "$B" \
    | /usr/bin/nc -l 127.0.0.1 47615 >/dev/null 2>&1 || sleep 0.3
done
