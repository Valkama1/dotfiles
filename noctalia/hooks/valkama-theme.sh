#!/bin/sh
# archer only: another machine must not push its wallpaper colours to docker-host / valkama.dev.
[ "$(uname -n)" = archer ] || exit 0
# Noctalia post_hook (theme.toml [theme.templates.user.valkama]): push the desktop
# palette to valkama.dev. Installed to ~/.config/noctalia/hooks/valkama-theme.sh;
# source lives in the portfolio repo (deploy/theme/).
#
#   - waits for 2 quiet minutes, so cycling wallpapers ends in one push, not ten
#   - nudges colours until text meets WCAG contrast (theme-gate on the VPS refuses
#     anything below 7:1 body text / 4.5:1 accents, so this is what keeps pushes landing)
#   - skips the push if the palette is the same as the last one sent
#
# The key can only feed theme-gate, which writes 9 validated colours to /theme.css.
# Log: ~/.cache/noctalia/valkama-theme.log. Force: noctalia msg templates-apply
IN="$HOME/.config/noctalia/generated/valkama-theme.json"
STATE="$HOME/.cache/noctalia/valkama-theme"
LOG="$HOME/.cache/noctalia/valkama-theme.log"
KEY="$HOME/.ssh/valkama_theme"
DEST="theme-push@46.224.251.211"
QUIET=${VALKAMA_THEME_QUIET:-120}

mkdir -p "$STATE"
me="$$.$(date +%s%N)"
echo "$me" >"$STATE/pending"

(
  sleep "$QUIET"
  # A newer change arrived while we waited: that invocation pushes, not us.
  [ "$(cat "$STATE/pending" 2>/dev/null)" = "$me" ] || exit 0

  exec 9>"$STATE/lock"
  flock -n 9 || exit 0

  tmp=$(mktemp) || exit 1
  trap 'rm -f "$tmp"' EXIT
  if ! python3 - "$IN" >"$tmp" <<'PY'
import colorsys, json, re, sys

ROLES = ("surface", "surface_variant", "outline", "on_surface", "on_surface_variant",
         "primary", "secondary", "tertiary", "error")
# Same thresholds as theme-gate, plus a little headroom for rounding.
TARGETS = {"on_surface": 7.1, "on_surface_variant": 4.6, "primary": 4.6,
           "secondary": 4.6, "tertiary": 4.6, "error": 4.6}

def rgb(h): return [int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)]
def hexs(c): return "#" + "".join(f"{round(x * 255):02x}" for x in c)
def lum(h):
    lin = lambda c: c / 12.92 if c <= 0.03928 else ((c + 0.055) / 1.055) ** 2.4
    r, g, b = (lin(c) for c in rgb(h))
    return 0.2126 * r + 0.7152 * g + 0.0722 * b
def contrast(a, b):
    x, y = sorted((lum(a), lum(b)), reverse=True)
    return (x + 0.05) / (y + 0.05)

src = json.load(open(sys.argv[1]))
pal = {}
for r in ROLES:
    v = str(src.get(r, "")).strip().lower()
    if not re.fullmatch(r"#[0-9a-f]{6}", v):
        sys.exit(f"bad colour for {r}: {v!r}")
    pal[r] = v

bg = pal["surface"]
step = 0.02 if lum(bg) <= 0.4 else -0.02     # dark theme: lighten text; light: darken
for role, target in TARGETS.items():
    h, l, s = colorsys.rgb_to_hls(*rgb(pal[role]))
    while contrast(pal[role], bg) < target and 0.0 < l < 1.0:
        l = min(1.0, max(0.0, l + step))
        pal[role] = hexs(colorsys.hls_to_rgb(h, l, s))
    if contrast(pal[role], bg) < target:
        sys.exit(f"{role} can't reach {target}:1 on {bg}; mid-tone background?")

print(json.dumps(pal, separators=(",", ":")))
PY
  then
    echo "$(date '+%F %T') palette rejected locally (see above), nothing pushed"
    exit 1
  fi

  if cmp -s "$tmp" "$STATE/last.json"; then
    echo "$(date '+%F %T') unchanged, skipped"
    exit 0
  fi

  if ssh -i "$KEY" -o IdentitiesOnly=yes -o BatchMode=yes -o StrictHostKeyChecking=yes \
       -o ConnectTimeout=10 "$DEST" theme <"$tmp"; then
    cp "$tmp" "$STATE/last.json"
    echo "$(date '+%F %T') pushed: $(cat "$tmp")"
  else
    echo "$(date '+%F %T') push FAILED"
  fi
) >>"$LOG" 2>&1 </dev/null &
