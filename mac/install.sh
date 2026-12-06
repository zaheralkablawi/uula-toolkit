#!/bin/sh
# UULA Toolkit — one-line install on Mac (nothing to unzip or allow in Privacy & Security):
#   curl -fsSL https://zaheralkablawi.github.io/uula-toolkit/mac/install.sh | sh
# Downloads the install file, the updater and install-mac.command into a temporary folder and runs the installer.
set -e
U=https://zaheralkablawi.github.io/uula-toolkit/mac
T=$(mktemp -d)
for f in UULA-Toolkit.xml update-mac.sh install-mac.command; do curl -fsSL "$U/$f?t=$(date +%s)" -o "$T/$f"; done
grep -q '</OfficeApp>' "$T/UULA-Toolkit.xml"
sh "$T/install-mac.command"
rm -rf "$T"
