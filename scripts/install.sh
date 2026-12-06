#!/bin/sh
# Builds On My Desk from source on this Mac and puts it in Applications.
#   curl -fsSL https://raw.githubusercontent.com/ba912/on-my-desk/main/scripts/install.sh | sh
# Built locally, so macOS does not show the "unverified developer" warning.
# Set ONMYDESK_DIR to install somewhere other than /Applications.
set -eu

if ! xcode-select -p >/dev/null 2>&1; then
    echo "Apple's command line tools are needed first. Run:  xcode-select --install"
    echo "Then run this installer again."
    exit 1
fi

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

echo "Downloading On My Desk…"
git clone --quiet --depth 1 https://github.com/ba912/on-my-desk.git "$WORK/on-my-desk"

echo "Building (about a minute)…"
"$WORK/on-my-desk/scripts/bundle.sh" >"$WORK/build.log" 2>&1 || { cat "$WORK/build.log"; exit 1; }

DEST="${ONMYDESK_DIR:-/Applications}"
[ -w "$DEST" ] || DEST="$HOME/Applications"   # no admin rights: use the per-user folder
mkdir -p "$DEST"

pkill -x OnMyDesk 2>/dev/null || true          # replace a running copy
rm -rf "$DEST/On My Desk.app"
cp -R "$WORK/on-my-desk/build/On My Desk.app" "$DEST/"

echo "Installed: $DEST/On My Desk.app"
open "$DEST/On My Desk.app"
