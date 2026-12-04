#!/usr/bin/env bash
# Test the SDDM config-precedence helpers against fixture trees.
#
# The case that matters is the last one: a drop-in naming our theme loses to a
# Current= left in /etc/sddm.conf by another theme's installer. Getting that
# backwards is what made setup.sh report success while the greeter kept
# rendering the old theme.
set -uo pipefail

HERE="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
readonly HERE
# shellcheck source=../themes/noctalia-sddm/conf-lib.sh
source "$HERE/../themes/noctalia-sddm/conf-lib.sh"

FIXTURES="$(mktemp -d)"
readonly FIXTURES
trap 'rm -rf "$FIXTURES"' EXIT

failures=0
pass() { printf '\033[1;32mok\033[0m   %s\n' "$1"; }
fail() { printf '\033[1;31mFAIL\033[0m %s\n     expected %q, got %q\n' "$1" "$2" "$3"; failures=$((failures + 1)); }

check() {
    local name="$1" expected="$2" actual="$3"
    if [[ "$actual" == "$expected" ]]; then pass "$name"; else fail "$name" "$expected" "$actual"; fi
}

# Build a fixture root. Args are "relative/path:content" pairs.
fixture() {
    local root="$FIXTURES/$1"; shift
    local spec path
    mkdir -p "$root/usr/lib/sddm/sddm.conf.d" "$root/etc/sddm.conf.d"
    for spec in "$@"; do
        path="$root/${spec%%:*}"
        mkdir -p "$(dirname "$path")"
        printf '%s\n' "${spec#*:}" > "$path"
    done
    printf '%s' "$root"
}

# --- sddm_theme_in -----------------------------------------------------------

one_file() {
    local f="$FIXTURES/one.conf"
    printf '%s\n' "$1" > "$f"
    sddm_theme_in "$f"
}

check "reads a plain Current" "maldives" \
    "$(one_file '[Theme]
Current=maldives')"

check "tolerates indentation and trailing space" "maldives" \
    "$(one_file '[Theme]
    Current =  maldives   ')"

check "ignores Current outside [Theme]" "" \
    "$(one_file '[Autologin]
Current=maldives')"

check "ignores commented-out Current" "" \
    "$(one_file '[Theme]
# Current=maldives')"

check "last Current in a file wins" "second" \
    "$(one_file '[Theme]
Current=first
Current=second')"

check "missing file yields nothing" "" "$(sddm_theme_in "$FIXTURES/nope.conf")"

# --- sddm_effective_theme ----------------------------------------------------

check "empty tree yields nothing" "" \
    "$(sddm_effective_theme "$(fixture empty)")"

check "a lone drop-in applies" "noctalia-sddm" \
    "$(sddm_effective_theme "$(fixture lone \
        'etc/sddm.conf.d/10-noctalia.conf:[Theme]
Current=noctalia-sddm')")"

check "a drop-in beats the system default" "noctalia-sddm" \
    "$(sddm_effective_theme "$(fixture over-default \
        'usr/lib/sddm/sddm.conf.d/default.conf:[Theme]
Current=maldives' \
        'etc/sddm.conf.d/10-noctalia.conf:[Theme]
Current=noctalia-sddm')")"

check "an empty system Current does not clear a drop-in" "noctalia-sddm" \
    "$(sddm_effective_theme "$(fixture empty-default \
        'usr/lib/sddm/sddm.conf.d/default.conf:[Theme]
Current=' \
        'etc/sddm.conf.d/10-noctalia.conf:[Theme]
Current=noctalia-sddm')")"

check "later drop-ins beat earlier ones" "zzz" \
    "$(sddm_effective_theme "$(fixture ordered \
        'etc/sddm.conf.d/10-noctalia.conf:[Theme]
Current=noctalia-sddm' \
        'etc/sddm.conf.d/90-other.conf:[Theme]
Current=zzz')")"

# The regression: this is exactly the state the machine was left in.
check "legacy /etc/sddm.conf outranks our drop-in" "sddm-astronaut-theme" \
    "$(sddm_effective_theme "$(fixture legacy \
        'etc/sddm.conf.d/10-noctalia.conf:[Theme]
Current=noctalia-sddm' \
        'etc/sddm.conf:[Theme]
    Current=sddm-astronaut-theme')")"

# ...and what disarming that file has to achieve.
check "commenting out the legacy Current hands it back" "noctalia-sddm" \
    "$(sddm_effective_theme "$(fixture disarmed \
        'etc/sddm.conf.d/10-noctalia.conf:[Theme]
Current=noctalia-sddm' \
        'etc/sddm.conf:[Theme]
# disabled by noctalia-sddm setup.sh:     Current=sddm-astronaut-theme')")"

if (( failures )); then
    printf '\n\033[1;31m%d test(s) failed\033[0m\n' "$failures"
    exit 1
fi
printf '\n\033[1;32mall config tests passed\033[0m\n'
