#!/bin/bash
# Installs FastFix Dashboard on a Mac (Apple chip or Intel, macOS 13.5 or later) and opens it.
# Your boards are not in the app, so installing over an older copy keeps them.
set -euo pipefail
FROM="${FASTFIX_RELEASES:-https://github.com/FastFix-SF/fastfix-dashboard-mac/releases/latest/download}"
APP="FastFix Dashboard.app"
[ "$(uname -s)" = Darwin ] || { echo "FastFix Dashboard is a Mac app."; exit 1; }
# 13.5 is the oldest macOS the engine inside the app (Node 23) is made for.
HAS="$(sw_vers -productVersion)"; MAJOR="${HAS%%.*}"; REST="${HAS#*.}"; MINOR="${REST%%.*}"
if [ "$MAJOR" -lt 13 ] || { [ "$MAJOR" -eq 13 ] && [ "${MINOR:-0}" -lt 5 ]; }; then echo "FastFix Dashboard needs macOS 13.5 or later. This Mac has macOS $HAS."; exit 1; fi
T="$(mktemp -d)"; M="$T/m"; mkdir "$M"
D="${FASTFIX_INSTALL_DIR:-/Applications}"; [ -w "$D" ] || { D="$HOME/Applications"; mkdir -p "$D"; }
NEW="$D/.FastFix Dashboard.new"
cleanup() { hdiutil detach -quiet "$M" 2>/dev/null || true; rm -rf "$T" "$NEW"; }
trap cleanup EXIT

echo "Downloading FastFix Dashboard…"
# Which version is the newest, then that very file. Each is asked for by an address of its own, because the public
# place can keep answering a plain address with the version before for a few minutes after a new one comes out.
curl -fsSL -o "$T/VERSION.txt" "$FROM/VERSION.txt?t=$(date +%s)" || { echo "The download did not work. Check the internet connection and try again."; exit 1; }
read -r VERSION SHA < "$T/VERSION.txt" || true
case "$VERSION" in ''|*[!0-9]*) echo "The download did not work. Check the internet connection and try again."; exit 1 ;; esac
curl -fL --progress-bar -o "$T/FastFix-Dashboard.dmg" "$FROM/FastFix-Dashboard.dmg?v=$VERSION" || { echo "The download did not work. Check the internet connection and try again."; exit 1; }
[ "$(shasum -a 256 "$T/FastFix-Dashboard.dmg" | cut -d' ' -f1)" = "$SHA" ] || { echo "The download is not the file that was announced. Nothing was changed. Try again."; exit 1; }
hdiutil attach -quiet -nobrowse -readonly -mountpoint "$M" "$T/FastFix-Dashboard.dmg"
[ -d "$M/$APP" ] || { echo "The download has no FastFix Dashboard in it. Nothing was changed."; exit 1; }

# The new copy is put beside the old one first, so a copy that fails half way leaves the old one working.
rm -rf "$NEW"; cp -R "$M/$APP" "$NEW"
xattr -dr com.apple.quarantine "$NEW" 2>/dev/null || true
# Stop the copy that is running from this folder: the app, then its engine.
RUNNING="^(/private)?${D#/private}/$APP/Contents/"
pkill -f "$RUNNING" 2>/dev/null || true
for _ in 1 2 3 4 5 6 7 8 9 10; do pgrep -f "$RUNNING" >/dev/null 2>&1 || break; sleep 0.5; done
pkill -9 -f "$RUNNING" 2>/dev/null || true
rm -rf "$D/$APP"
mv "$NEW" "$D/$APP"
[ -n "${FASTFIX_NO_OPEN:-}" ] || open "$D/$APP"
echo "FastFix Dashboard (version $VERSION) is in $D and open. It keeps itself up to date."
