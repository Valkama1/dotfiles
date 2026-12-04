#!/usr/bin/env bash
# Remove the noctalia-sddm greeter theme and put the previous one back.
#
#   sudo ./uninstall.sh            remove
#   sudo ./uninstall.sh --check    report what would change, touch nothing
#   sudo ./uninstall.sh --purge    also delete the generated palette and wallpaper
#
# By default the generated data in /var/lib/sddm-noctalia is KEPT, so a
# reinstall picks up the current palette without waiting for Noctalia to
# re-render. Pass --purge to remove it too.
#
# A display manager that fails to start locks you out of the machine, so this
# restores a working theme before deleting anything, and refuses to leave SDDM
# pointing at a theme that is not on disk.
set -euo pipefail

SOURCE_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
readonly SOURCE_DIR
# shellcheck source=conf-lib.sh
source "$SOURCE_DIR/conf-lib.sh" || {
    printf 'cannot read %s\n' "$SOURCE_DIR/conf-lib.sh" >&2; exit 1
}

readonly THEME_NAME=noctalia-sddm
readonly THEME_DIR="/usr/share/sddm/themes/$THEME_NAME"
readonly THEMES_ROOT=/usr/share/sddm/themes
readonly DATA_DIR=/var/lib/sddm-noctalia
readonly FACES_DIR=/usr/share/sddm/faces
readonly SDDM_CONF=/etc/sddm.conf.d/10-noctalia.conf
readonly LEGACY_CONF=/etc/sddm.conf
readonly LEGACY_BACKUP=/etc/sddm.conf.pre-noctalia
readonly PREVIOUS_THEME_FILE="$DATA_DIR/.previous-theme"

CHECK_ONLY=0
PURGE=0
for arg in "$@"; do
    case "$arg" in
        --check) CHECK_ONLY=1 ;;
        --purge) PURGE=1 ;;
        *) printf 'unknown option: %s\n' "$arg" >&2; exit 2 ;;
    esac
done

log()  { printf '\033[1;34m::\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m!!\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31mxx\033[0m %s\n' "$*" >&2; exit 1; }

run() {
    if (( CHECK_ONLY )); then
        printf '   would run: %s\n' "$*"
    else
        "$@"
    fi
}

preflight() {
    [[ $EUID -eq 0 ]] || die "must run as root: sudo $0"
}

# Pick the theme to hand back to: the one recorded at install time if it still
# exists, otherwise any installed theme, so SDDM is never left pointing at
# nothing.
restore_theme() {
    local previous=""

    if [[ -r "$PREVIOUS_THEME_FILE" ]]; then
        previous="$(head -1 "$PREVIOUS_THEME_FILE")"
        log "previous theme recorded at install: $previous"
    fi

    if [[ -n "$previous" && ! -d "$THEMES_ROOT/$previous" ]]; then
        warn "recorded theme '$previous' is no longer installed"
        previous=""
    fi

    if [[ -z "$previous" ]]; then
        previous="$(find "$THEMES_ROOT" -mindepth 1 -maxdepth 1 -type d \
                    -not -name "$THEME_NAME" -printf '%f\n' 2>/dev/null | sort | head -1)"
        [[ -n "$previous" ]] && warn "falling back to installed theme: $previous"
    fi

    if [[ -z "$previous" ]]; then
        warn "no other SDDM theme is installed"
        warn "  removing $SDDM_CONF and letting SDDM use its built-in default"
        run rm -f "$SDDM_CONF"
        return
    fi

    log "pointing SDDM at $previous"
    if (( CHECK_ONLY )); then
        printf '   would write: %s (Current=%s)\n' "$SDDM_CONF" "$previous"
        return
    fi
    cat > "$SDDM_CONF" <<EOF
# Written by ${THEME_NAME}'s uninstall.sh, restoring the pre-install theme.
[Theme]
Current=$previous
EOF
}

# setup.sh comments out the Current= in /etc/sddm.conf so ours can win. Put the
# original back, unless it names a theme that has since been removed - restoring
# a pointer to a missing theme would hand the user a broken greeter.
restore_legacy_conf() {
    [[ -f "$LEGACY_BACKUP" ]] || return 0

    local previous
    previous="$(sddm_theme_in "$LEGACY_BACKUP")"
    if [[ -n "$previous" && ! -d "$THEMES_ROOT/$previous" ]]; then
        warn "$LEGACY_BACKUP names '$previous', which is not installed"
        warn "  leaving $LEGACY_CONF disabled; the backup stays at $LEGACY_BACKUP"
        return
    fi

    log "restoring $LEGACY_CONF from $LEGACY_BACKUP"
    run cp -a "$LEGACY_BACKUP" "$LEGACY_CONF"
    run rm -f "$LEGACY_BACKUP"
}

remove_theme() {
    if [[ ! -d "$THEME_DIR" ]]; then
        log "$THEME_DIR is already gone"
        return
    fi
    # Guard against a mistyped constant ever pointing this at something else.
    [[ "$THEME_DIR" == "$THEMES_ROOT/$THEME_NAME" ]] || die "refusing to remove $THEME_DIR"
    log "removing $THEME_DIR"
    run rm -rf "$THEME_DIR"
}

remove_avatar() {
    local icon
    while IFS= read -r icon; do
        [[ -e "$icon" ]] || continue
        log "removing seeded avatar $icon"
        run rm -f "$icon"
    done < <(find "$FACES_DIR" -maxdepth 1 -name '*.face.icon' 2>/dev/null)
}

remove_data() {
    if (( ! PURGE )); then
        log "keeping generated data in $DATA_DIR (pass --purge to delete)"
        return
    fi
    [[ -d "$DATA_DIR" ]] || { log "$DATA_DIR is already gone"; return; }
    [[ "$DATA_DIR" == /var/lib/sddm-noctalia ]] || die "refusing to remove $DATA_DIR"
    log "removing $DATA_DIR"
    run rm -rf "$DATA_DIR"
}

report_leftovers() {
    local user="${SUDO_USER:-}"
    [[ -n "$user" ]] || return 0
    local cfg="/home/$user/.config/noctalia"

    grep -qs 'templates.user.sddm' "$cfg/theme.toml" 2>/dev/null && {
        warn "Noctalia still renders the SDDM palette."
        warn "  Remove the [theme.templates.user.sddm] block from $cfg/theme.toml"
    }
    grep -qs 'sddm-wallpaper.sh' "$cfg/hooks.toml" 2>/dev/null && {
        warn "Noctalia still copies the wallpaper for SDDM."
        warn "  Remove the wallpaper_changed hook from $cfg/hooks.toml"
    }
    return 0
}

verify() {
    local current
    current="$(sddm_effective_theme)"

    if [[ -z "$current" ]]; then
        log "SDDM has no explicit theme set; its built-in default applies"
    elif [[ -d "$THEMES_ROOT/$current" ]]; then
        log "SDDM now uses '$current', which is installed"
    else
        die "SDDM points at '$current', which is NOT installed - fix before rebooting"
    fi
    [[ ! -d "$THEME_DIR" ]] || warn "$THEME_DIR still exists"
}

main() {
    preflight
    restore_theme        # hand back a working theme BEFORE deleting ours
    restore_legacy_conf  # ...and undo the edit setup.sh made to /etc/sddm.conf
    remove_theme
    remove_avatar
    remove_data
    (( CHECK_ONLY )) || verify
    report_leftovers

    log "done."
    if (( CHECK_ONLY )); then
        log "this was --check; nothing was modified"
    else
        log "verify the restored theme before rebooting:"
        log "  QT_ASSUME_STDERR_HAS_CONSOLE=1 sddm-greeter-qt6 --test-mode --theme $THEMES_ROOT/<theme>"
    fi
}

main "$@"
