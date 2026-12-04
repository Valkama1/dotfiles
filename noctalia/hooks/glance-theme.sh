#!/bin/sh
# archer only: another machine must not push its wallpaper colours to docker-host / valkama.dev.
[ "$(uname -n)" = archer ] || exit 0
# Noctalia post_hook (theme.toml [theme.templates.user.glance]): turn the rendered palette into Glance's
# theme (HSL "H S L") and copy it to docker-host, where /srv/glance/config/theme.yml is included by
# glance.yml and Glance auto-reloads. Runs detached so Noctalia never waits on the network.
# Log: ~/.cache/noctalia/glance-theme.log. Manual run: noctalia msg templates-apply
IN="$HOME/.config/noctalia/generated/glance-theme.json"
LOG="$HOME/.cache/noctalia/glance-theme.log"
DEST="felix@10.10.20.6:/srv/glance/config/theme.yml"
(
  sleep 1   # let Noctalia finish writing the file
  tmp=$(mktemp) || exit 1
  if python3 - "$IN" > "$tmp" <<'PY'
import colorsys, json, re, sys
c = json.load(open(sys.argv[1]))
def hsl(hexs):
    h = hexs.strip().lstrip("#")
    if not re.fullmatch(r"[0-9a-fA-F]{6}", h):
        raise SystemExit(f"bad colour {hexs!r}")
    r, g, b = (int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))
    hh, ll, ss = colorsys.rgb_to_hls(r, g, b)
    return round(hh * 360), round(ss * 100), round(ll * 100)
bg, pr, er = hsl(c["surface"]), hsl(c["primary"]), hsl(c["error"])
light = bg[2] > 50
# Glance uses "negative" for down/LIVE/failures. Wallpaper schemes sometimes derive a tan/orange "error"
# that looks like the accent - only keep it when it is clearly red, else use a red that fits the mode.
if not ((er[0] <= 15 or er[0] >= 330) and er[1] >= 45):
    er = (350, 60, 45) if light else (350, 70, 65)
print("# GENERATED from Noctalia's palette by ~/.config/noctalia/hooks/glance-theme.sh on archer - do not edit.")
print(f"light: {'true' if light else 'false'}")
print("background-color: %d %d %d" % bg)
print("primary-color: %d %d %d" % pr)
print("negative-color: %d %d %d" % er)
print("positive-color: %s" % ("115 45 38" if light else "115 54 76"))   # keep 'OK/up' green
print("contrast-multiplier: %s" % ("1.1" if light else "1.2"))
PY
  then
    scp -q -o BatchMode=yes -o ConnectTimeout=10 "$tmp" "$DEST" \
      && echo "$(date '+%F %T') pushed: $(grep -E '^(light|background|primary)' "$tmp" | tr '\n' ' ')" \
      || echo "$(date '+%F %T') scp to docker-host FAILED"
  else
    echo "$(date '+%F %T') palette conversion FAILED"
  fi
  rm -f "$tmp"
) >> "$LOG" 2>&1 &
exit 0
