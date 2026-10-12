#!/usr/bin/env bash
# Publish the current wallpaper where the SDDM greeter can read it.
#
# The greeter runs as the `sddm` user and cannot traverse $HOME (mode 700), so
# the image is copied out rather than linked. /var/lib/sddm-noctalia is created
# by the theme's setup.sh and owned by this user, so no privilege is needed.
#
# Fired by Noctalia's `wallpaper_changed` hook, which sets NOCTALIA_WALLPAPER_PATH.
# With per-connector wallpapers the hook fires once per connector and the last
# one wins: SDDM shows a single wallpaper on every screen.
set -euo pipefail

readonly DEST_DIR=/var/lib/sddm-noctalia
readonly DEST="$DEST_DIR/wallpaper"

# Not an error: the theme simply is not installed on this machine.
[[ -d "$DEST_DIR" && -w "$DEST_DIR" ]] || exit 0

src="${NOCTALIA_WALLPAPER_PATH:-}"
[[ -n "$src" && -r "$src" ]] || exit 0

# Copy to a temp file in the same directory then rename, so the greeter can
# never read a half-written image.
tmp="$(mktemp "$DEST_DIR/.wallpaper.XXXXXX")"
trap 'rm -f "$tmp"' EXIT
cp -- "$src" "$tmp"
chmod 644 "$tmp"
mv -- "$tmp" "$DEST"
trap - EXIT
