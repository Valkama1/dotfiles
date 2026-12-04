#!/usr/bin/env bash
# Install the noctalia-sddm greeter theme.
#
#   sudo ./setup.sh            install
#   sudo ./setup.sh --check    report what would change, touch nothing
#
# Idempotent. The theme is COPIED into /usr/share rather than symlinked from the
# dotfiles repo: the greeter runs as the `sddm` user and cannot traverse $HOME,
# which is mode 700.
#
# The ownership split is deliberate. Everything under /usr/share stays root-owned
# and read-only, so nothing the desktop user can write is ever executed as the
# sddm user. Only data - the palette and the wallpaper - lives in the user-owned
# /var/lib/sddm-noctalia, reached through a root-owned symlink.
set -euo pipefail

SOURCE_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
readonly SOURCE_DIR
readonly THEME_NAME=noctalia-sddm
readonly THEME_DIR="/usr/share/sddm/themes/$THEME_NAME"
readonly DATA_DIR=/var/lib/sddm-noctalia
readonly FACES_DIR=/usr/share/sddm/faces
readonly TABLER_SRC=/usr/share/noctalia/assets/fonts/noctalia-tabler.ttf
readonly TABLER_LICENSE=/usr/share/noctalia/assets/fonts/tabler-icons-license.txt
readonly SDDM_CONF=/etc/sddm.conf.d/10-noctalia.conf
# The legacy config file. SDDM reads it LAST, so anything it sets outranks our
# drop-in - see conf-lib.sh.
readonly LEGACY_CONF=/etc/sddm.conf
readonly LEGACY_BACKUP=/etc/sddm.conf.pre-noctalia
readonly PREVIOUS_THEME_FILE="$DATA_DIR/.previous-theme"

# shellcheck source=conf-lib.sh
source "$SOURCE_DIR/conf-lib.sh" || {
    printf 'cannot read %s\n' "$SOURCE_DIR/conf-lib.sh" >&2; exit 1
}

CHECK_ONLY=0
[[ "${1:-}" == "--check" ]] && CHECK_ONLY=1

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

# The user who will own the data directory: the human behind sudo, not root.
target_user() {
    if [[ -n "${SUDO_USER:-}" && "$SUDO_USER" != "root" ]]; then
        printf '%s' "$SUDO_USER"
    else
        die "run with sudo from your normal user; cannot tell who should own $DATA_DIR"
    fi
}

preflight() {
    [[ $EUID -eq 0 ]] || die "must run as root: sudo $0"
    command -v sddm >/dev/null || die "sddm is not installed"
    [[ -f "$SOURCE_DIR/Main.qml" ]] || die "run this from inside the theme directory"
}

# Record whatever theme was active before us, so uninstall.sh can put it back.
remember_previous_theme() {
    local current
    current="$(sddm_effective_theme)"
    # Never record ourselves: that would make uninstall a no-op.
    [[ -n "$current" && "$current" != "$THEME_NAME" ]] || current="maldives"

    if (( CHECK_ONLY )); then
        printf '   would record previous theme: %s\n' "$current"
        return
    fi
    [[ -e "$PREVIOUS_THEME_FILE" ]] && return   # keep the ORIGINAL, not our own
    printf '%s\n' "$current" > "$PREVIOUS_THEME_FILE"
    log "recorded previous theme: $current"
}

install_theme() {
    log "installing theme to $THEME_DIR"
    run install -d -m 755 "$THEME_DIR"

    local rel
    while IFS= read -r -d '' rel; do
        rel="${rel#"$SOURCE_DIR"/}"
        # Themes/noctalia.conf becomes a symlink below, never a copied file.
        [[ "$rel" == "Themes/noctalia.conf" ]] && continue
        [[ "$rel" == setup.sh || "$rel" == uninstall.sh ]] && continue
        run install -Dm644 "$SOURCE_DIR/$rel" "$THEME_DIR/$rel"
    done < <(find "$SOURCE_DIR" -type f -not -name '.gitkeep' -print0)

    run install -Dm755 "$SOURCE_DIR/setup.sh" "$THEME_DIR/setup.sh"
    run install -Dm755 "$SOURCE_DIR/uninstall.sh" "$THEME_DIR/uninstall.sh"
}

install_font() {
    if [[ ! -r "$TABLER_SRC" ]]; then
        warn "Noctalia's Tabler font not found at $TABLER_SRC"
        warn "  icons will fall back to Unicode glyphs; install noctalia to fix"
        return
    fi
    log "installing the Tabler icon font"
    run install -Dm644 "$TABLER_SRC" "$THEME_DIR/Fonts/noctalia-tabler.ttf"
    [[ -r "$TABLER_LICENSE" ]] && \
        run install -Dm644 "$TABLER_LICENSE" "$THEME_DIR/Fonts/tabler-icons-license.txt"
    return 0
}

setup_data_dir() {
    local user
    user="$(target_user)"

    log "creating $DATA_DIR owned by $user"
    run install -d -o "$user" -g "$user" -m 755 "$DATA_DIR"

    # Seed a palette so the first boot has colours before Noctalia ever renders.
    if [[ ! -e "$DATA_DIR/theme.conf" ]]; then
        log "seeding the palette from Themes/default.conf"
        run install -o "$user" -g "$user" -m 644 \
            "$SOURCE_DIR/Themes/default.conf" "$DATA_DIR/theme.conf"
    else
        log "palette already present; leaving it alone"
    fi

    log "linking Themes/noctalia.conf -> $DATA_DIR/theme.conf"
    run ln -sfn "$DATA_DIR/theme.conf" "$THEME_DIR/Themes/noctalia.conf"
}

seed_avatar() {
    local user avatar shell_toml
    user="$(target_user)"
    shell_toml="/home/$user/.config/noctalia/shell.toml"

    [[ -r "$shell_toml" ]] || { log "no $shell_toml; skipping avatar"; return; }

    avatar="$(sed -n 's/^ *avatar_path *= *"\([^"]*\)".*/\1/p' "$shell_toml" | head -1)"
    [[ -n "$avatar" ]] || { log "no avatar_path set; skipping avatar"; return; }
    avatar="${avatar/#\~//home/$user}"

    if [[ ! -r "$avatar" ]]; then
        warn "avatar_path points at $avatar, which is not readable; skipping"
        return
    fi

    # shell.toml can point at a non-image; installing that would give the greeter
    # a broken face icon rather than the intended fallback.
    if ! file --mime-type -b "$avatar" | grep -q '^image/'; then
        warn "avatar_path points at $avatar, which is not an image"
        warn "  ($(file -b "$avatar" | cut -c1-40)) - skipping"
        return
    fi

    log "seeding $FACES_DIR/$user.face.icon"
    run install -Dm644 "$avatar" "$FACES_DIR/$user.face.icon"
}

select_theme() {
    log "selecting $THEME_NAME in $SDDM_CONF"
    if (( CHECK_ONLY )); then
        printf '   would write: %s\n' "$SDDM_CONF"
        return
    fi
    install -d -m 755 "$(dirname "$SDDM_CONF")"
    cat > "$SDDM_CONF" <<EOF
# Written by the noctalia-sddm theme's setup.sh.
# Remove with: sudo $THEME_DIR/uninstall.sh
[Theme]
Current=$THEME_NAME
EOF
}

# A Current= in /etc/sddm.conf outranks every drop-in, so another theme's
# installer leaving one there makes our $SDDM_CONF a no-op - silently, since
# SDDM logs no complaint. Comment the line out, keeping a backup, rather than
# deleting a file we did not create. Current= exists only under [Theme] in
# SDDM's schema, so matching it unqualified is safe.
disarm_legacy_conf() {
    [[ -f "$LEGACY_CONF" ]] || return 0

    local current
    current="$(sddm_theme_in "$LEGACY_CONF")"
    [[ -n "$current" && "$current" != "$THEME_NAME" ]] || return 0

    warn "$LEGACY_CONF sets Current=$current, which outranks $SDDM_CONF"
    if (( CHECK_ONLY )); then
        printf '   would back it up to %s and comment that line out\n' "$LEGACY_BACKUP"
        return
    fi
    [[ -e "$LEGACY_BACKUP" ]] || cp -a "$LEGACY_CONF" "$LEGACY_BACKUP"
    sed -i 's|^[[:space:]]*Current[[:space:]]*=.*|# disabled by noctalia-sddm setup.sh: &|' \
        "$LEGACY_CONF"
    log "disabled Current= in $LEGACY_CONF (backup: $LEGACY_BACKUP)"
}

verify() {
    local failures=0
    [[ -f "$THEME_DIR/Main.qml" ]]             || { warn "Main.qml missing"; failures=1; }
    [[ -L "$THEME_DIR/Themes/noctalia.conf" ]] || { warn "config symlink missing"; failures=1; }
    [[ -r "$THEME_DIR/Themes/noctalia.conf" ]] || { warn "config symlink dangles"; failures=1; }
    [[ -d "$DATA_DIR" ]]                       || { warn "$DATA_DIR missing"; failures=1; }
    # Nothing the desktop user can write may live under the theme directory.
    local writable
    writable="$(find "$THEME_DIR" -type f -user "$(target_user)" -print -quit)"
    [[ -z "$writable" ]] || { warn "user-writable file inside theme dir: $writable"; failures=1; }
    # Writing $SDDM_CONF is not the same as winning. Resolve the merged config
    # the way SDDM does and confirm we are the theme that comes out.
    local effective
    effective="$(sddm_effective_theme)"
    [[ "$effective" == "$THEME_NAME" ]] || {
        warn "SDDM resolves to '${effective:-<none>}', not $THEME_NAME"
        warn "  something later in the config still wins; see sddm.conf(5)"
        failures=1
    }
    (( failures == 0 )) || die "verification failed"
    log "verified"
}

main() {
    preflight
    install_theme
    install_font
    setup_data_dir
    remember_previous_theme
    seed_avatar
    select_theme
    disarm_legacy_conf   # must follow remember_previous_theme
    (( CHECK_ONLY )) || verify

    log "done."
    if (( CHECK_ONLY )); then
        log "this was --check; nothing was modified"
    else
        log "preview it without logging out:"
        log "  QT_ASSUME_STDERR_HAS_CONSOLE=1 sddm-greeter-qt6 --test-mode --theme $THEME_DIR"
        log "uninstall with: sudo $THEME_DIR/uninstall.sh"
    fi
}

main "$@"
