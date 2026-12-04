#!/usr/bin/env bash
# Provision this Hyprland + Noctalia setup on an Arch machine.
#
#   ./install.sh            install everything
#   ./install.sh --check    report what would change, touch nothing
#
# Idempotent: safe to re-run after a pull. Never runs as root; escalates with
# sudo only for pacman.
set -euo pipefail

# Declared then assigned, so the command substitution's exit status is not
# masked by `readonly` (shellcheck SC2155).
REPO_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
readonly REPO_DIR
readonly CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
readonly STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}"

# Directories this repo owns and links into place when it lives elsewhere.
readonly MANAGED_DIRS=(hypr noctalia kitty yazi atuin nvim MangoHud sddm)

# The floor: everything the config itself calls (all official repos). The
# full sets live in pkglist/ - see install_packages.
readonly PACKAGES=(
    hyprland                     # compositor
    noctalia                     # shell (v5)
    xdg-desktop-portal-hyprland  # screen sharing, file pickers
    hyprpolkitagent              # auth prompts
    qt6-wayland                  # Qt apps under Wayland
    kitty                        # terminal, SUPER+Q and SUPER+E
    yazi                         # file manager, SUPER+E
    grim slurp swappy            # screenshot-edit.sh
    wl-clipboard                 # SUPER+SHIFT+V paste
    ydotool                      # SUPER+SHIFT+V typing
    playerctl                    # media-key.sh seeking
    brightnessctl                # brightness fallback
    libnotify                    # notify-send, monitor-toggle.sh
    lua                          # luac -p, config validation
    sddm                         # display manager, noctalia-sddm theme
    qt6-svg                      # SVG rendering in the greeter
    qt6-virtualkeyboard          # on-screen keyboard at the login screen
)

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

#--- Preflight --------------------------------------------------------------

preflight() {
    [[ $EUID -ne 0 ]] || die "do not run as root; sudo is used only for pacman"
    command -v pacman >/dev/null || die "this installer is Arch-only (no pacman found)"
    log "host: $(uname -n), repo: $REPO_DIR"
}

#--- Packages ---------------------------------------------------------------

# Package lists live in pkglist/: common-{repo,aur}.txt for every machine,
# plus <hostname>-{repo,aur}.txt for that host only (archer's are a snapshot of
# everything installed there). PACKAGES above is the floor the config itself
# calls and is always included. One name per line; # comments allowed.
read_list() {
    [[ -f "$1" ]] || return 0
    sed -e 's/#.*//' -e 's/[[:space:]]//g' "$1" | grep -v '^$' || true
}

install_packages() {
    local host repo_pkgs aur_pkgs missing_repo=() missing_aur=() pkg helper=""
    host="$(uname -n)"
    mapfile -t repo_pkgs < <( { printf '%s\n' "${PACKAGES[@]}"
                                read_list "$REPO_DIR/pkglist/common-repo.txt"
                                read_list "$REPO_DIR/pkglist/$host-repo.txt"; } | sort -u)
    mapfile -t aur_pkgs  < <( { read_list "$REPO_DIR/pkglist/common-aur.txt"
                                read_list "$REPO_DIR/pkglist/$host-aur.txt"; } | sort -u)

    for pkg in "${repo_pkgs[@]}"; do pacman -Qq "$pkg" >/dev/null 2>&1 || missing_repo+=("$pkg"); done
    for pkg in "${aur_pkgs[@]}";  do pacman -Qq "$pkg" >/dev/null 2>&1 || missing_aur+=("$pkg");  done

    if (( ${#missing_repo[@]} == 0 )); then
        log "all ${#repo_pkgs[@]} repo packages installed"
    else
        log "installing ${#missing_repo[@]} repo package(s): ${missing_repo[*]}"
        # No --noconfirm: a conflict (e.g. a package another one replaces) needs a human answer.
        run sudo pacman -S --needed "${missing_repo[@]}"
    fi

    if (( ${#missing_aur[@]} == 0 )); then
        log "all ${#aur_pkgs[@]} AUR packages installed"
        return
    fi
    command -v paru >/dev/null && helper=paru
    [[ -z "$helper" ]] && command -v yay >/dev/null && helper=yay
    if [[ -z "$helper" ]]; then
        warn "no AUR helper (paru/yay); install these by hand: ${missing_aur[*]}"
        return
    fi
    log "installing ${#missing_aur[@]} AUR package(s) with $helper: ${missing_aur[*]}"
    run "$helper" -S --needed "${missing_aur[@]}"
}

#--- Config linking ---------------------------------------------------------

link_configs() {
    if [[ "$REPO_DIR" == "$CONFIG_HOME" ]]; then
        log "repo is \$XDG_CONFIG_HOME; nothing to link"
        return
    fi

    log "linking managed directories into $CONFIG_HOME"
    local dir source target
    for dir in "${MANAGED_DIRS[@]}"; do
        source="$REPO_DIR/$dir"
        target="$CONFIG_HOME/$dir"

        [[ -d "$source" ]] || continue

        if [[ -L "$target" && "$(readlink -f "$target")" == "$source" ]]; then
            continue                              # already correct
        fi

        if [[ -e "$target" && ! -L "$target" ]]; then
            warn "backing up existing $target -> $target.bak"
            run mv "$target" "$target.bak"
        fi

        run mkdir -p "$CONFIG_HOME"
        run ln -sfn "$source" "$target"
        log "  linked $dir"
    done
}

#--- Host monitor profile ---------------------------------------------------

setup_host() {
    local host hosts_dir host_file
    host="$(uname -n)"
    hosts_dir="$CONFIG_HOME/hypr/hosts"
    host_file="$hosts_dir/$host.lua"

    if [[ -f "$host_file" ]]; then
        log "host profile exists: hosts/$host.lua"
        return
    fi

    # Without this, lib/monitors.lua would fall back to hosts/default.lua,
    # whose specs name this desktop's connectors - wrong on any other machine.
    log "no host profile for '$host'; creating one that auto-detects outputs"
    log "  edit $host_file once you know this machine's connectors:"
    hyprctl monitors all 2>/dev/null | grep -E '^Monitor' | head -10 \
        || log "  (Hyprland is not running; run 'hyprctl monitors all' inside a session)"

    run mkdir -p "$hosts_dir"
    if (( ! CHECK_ONLY )); then
        cat > "$host_file" <<EOF
-- Monitor profiles for $host.
-- Generated by install.sh. Replace the auto profile with real connectors:
-- run 'hyprctl monitors all' to list them.
return {
    default_profile = "auto",

    profiles = {
        auto = {
            { output = "", mode = "preferred", position = "auto", scale = "auto" },
        },
    },
}
EOF
    fi
}

#--- Per-host files ---------------------------------------------------------

# hosts/common/ and hosts/<hostname>/ mirror $HOME. Every file in common/ is
# symlinked to the same path under $HOME on every machine, every file in
# <hostname>/ on that host only - hardware-specific audio rules, scripts
# that only make sense on one machine. The link targets are listed in
# .gitignore so the shared tree never tracks them.
link_host_files() {
    local host dir host_dir file rel target
    host="$(uname -n)"

    for dir in common "$host"; do
        host_dir="$REPO_DIR/hosts/$dir"
        if [[ ! -d "$host_dir" ]]; then
            log "no per-host files in hosts/$dir"
            continue
        fi

        log "linking files from hosts/$dir"
        while IFS= read -r -d '' file; do
            rel="${file#"$host_dir"/}"
            target="$HOME/$rel"

            if [[ -L "$target" && "$(readlink -f "$target")" == "$file" ]]; then
                continue                          # already correct
            fi
            if [[ -e "$target" && ! -L "$target" ]]; then
                warn "backing up existing $target -> $target.bak"
                run mv "$target" "$target.bak"
            fi
            run mkdir -p "$(dirname "$target")"
            run ln -sfn "$file" "$target"
            log "  linked ~/$rel"
        done < <(find "$host_dir" -type f -print0)
    done
}

#--- System files -----------------------------------------------------------

# system/common/ and system/<hostname>/ mirror /. Files are COPIED (root-owned,
# 0644) rather than linked - /etc must not depend on a user's home. Only changed
# files are written, and only the services whose files changed are reloaded.
install_system_files() {
    local host dir sys_dir file rel target changed=()
    host="$(uname -n)"

    for dir in common "$host"; do
        sys_dir="$REPO_DIR/system/$dir"
        [[ -d "$sys_dir" ]] || continue
        while IFS= read -r -d '' file; do
            rel="${file#"$sys_dir"}"                    # keeps the leading /
            target="$rel"
            if [[ -f "$target" ]] && cmp -s "$file" "$target"; then
                continue
            fi
            if (( CHECK_ONLY )); then
                log "  would install $target"
                diff -u "$target" "$file" 2>/dev/null | sed -n '1,20p' || true
                continue
            fi
            log "  installing $target"
            local mode=0644
            [[ -x "$file" ]] && mode=0755             # e.g. NetworkManager dispatcher scripts
            sudo install -D -m "$mode" -o root -g root "$file" "$target"
            changed+=("$target")
        done < <(find "$sys_dir" -type f -print0)
    done

    (( ${#changed[@]} )) || { log "system files up to date"; return; }

    local f
    for f in "${changed[@]}"; do
        case "$f" in
            /etc/nftables.conf)
                sudo nft -c -f /etc/nftables.conf || die "nftables.conf does not parse"
                sudo systemctl enable nftables.service
                sudo nft -f /etc/nftables.conf
                log "  firewall loaded" ;;
            /etc/ssh/sshd_config.d/*)
                sudo sshd -t || die "sshd config does not validate"
                systemctl is-active --quiet sshd && sudo systemctl reload sshd
                log "  sshd reloaded" ;;
            /etc/NetworkManager/dispatcher.d/*)
                log "  NetworkManager hook installed (runs on the next network change)" ;;
            /etc/NetworkManager/conf.d/*)
                sudo nmcli general reload conf
                log "  NetworkManager config reloaded" ;;
        esac
    done
}

#--- Runtime state ----------------------------------------------------------

setup_state() {
    log "preparing runtime directories"
    run mkdir -p "$STATE_HOME/hypr"
    run mkdir -p "$CONFIG_HOME/hypr/theme"
    run mkdir -p "$HOME/Pictures/Screenshots"

    # Seed the monitor profile from the host module's default.
    local state_file="$STATE_HOME/hypr/monitor-profile"
    if [[ ! -f "$state_file" ]]; then
        local host_file default_profile
        host_file="$CONFIG_HOME/hypr/hosts/$(uname -n).lua"
        [[ -f "$host_file" ]] || host_file="$CONFIG_HOME/hypr/hosts/default.lua"
        default_profile="$(sed -n 's/.*default_profile *= *"\([^"]*\)".*/\1/p' \
            "$host_file" 2>/dev/null | head -1)"
        default_profile="${default_profile:-auto}"
        log "seeding monitor profile: $default_profile"
        (( CHECK_ONLY )) || printf '%s\n' "$default_profile" > "$state_file"
    fi
}

#--- Services ---------------------------------------------------------------

enable_services() {
    # System units the desktop relies on, enabled only when their package is
    # installed. A fresh install has none of them on (12-04 reinstall: no
    # greeter, no Bluetooth, no power profiles, no Tailscale after install.sh).
    local unit
    for unit in sddm.service bluetooth.service power-profiles-daemon.service tailscaled.service; do
        systemctl list-unit-files "$unit" >/dev/null 2>&1 || continue
        systemctl is-enabled --quiet "$unit" 2>/dev/null && continue
        log "enabling $unit"
        run sudo systemctl enable "$unit"
    done
    if systemctl --user list-unit-files syncthing.service >/dev/null 2>&1 \
        && ! systemctl --user is-enabled --quiet syncthing.service 2>/dev/null; then
        log "enabling syncthing user service"
        run systemctl --user enable --now syncthing.service
    fi

    # ydotool needs its daemon for SUPER+SHIFT+V.
    if systemctl --user list-unit-files ydotool.service >/dev/null 2>&1; then
        log "enabling ydotool user service"
        run systemctl --user enable --now ydotool.service
    else
        warn "no ydotool user unit found; SUPER+SHIFT+V paste may not work"
    fi
}

#--- SDDM theme -------------------------------------------------------------

setup_sddm() {
    local setup="$CONFIG_HOME/sddm/themes/noctalia-sddm/setup.sh"

    if [[ ! -x "$setup" ]]; then
        warn "no SDDM theme installer at $setup; skipping"
        return
    fi

    # The theme's own setup.sh is the single implementation; this is just the
    # caller. It needs root to write /usr/share and /var/lib.
    log "installing the noctalia-sddm greeter theme"
    if (( CHECK_ONLY )); then
        # -n: never prompt. A --check run without a terminal (or a cached
        # sudo ticket) would otherwise count as failed logins - three of
        # those and pam_faillock locks the account for 10 minutes.
        sudo -n "$setup" --check 2>/dev/null \
            || warn "skipping the greeter check (needs a cached sudo ticket; run 'sudo -v' first)"
    else
        sudo "$setup"
    fi
}

#--- Theme ------------------------------------------------------------------

render_theme() {
    if ! command -v noctalia >/dev/null; then
        warn "noctalia not on PATH; skipping theme render"
        return
    fi

    log "rendering the Hyprland color template"
    if noctalia msg status >/dev/null 2>&1; then
        run noctalia msg templates-apply
    else
        warn "Noctalia is not running; colors render on first launch"
    fi
}

#--- Verification -----------------------------------------------------------

verify() {
    local failures=0
    local file

    log "validating Lua"
    while IFS= read -r -d '' file; do
        if ! luac -p "$file" >/dev/null 2>&1; then
            warn "  invalid Lua: $file"
            failures=$(( failures + 1 ))
        fi
    done < <(find "$CONFIG_HOME/hypr" -name '*.lua' -not -path '*/theme/*' -print0)

    if command -v shellcheck >/dev/null; then
        log "validating shell scripts"
        while IFS= read -r -d '' file; do
            # -x from the script's own directory so `source ./lib.sh` is followed.
            if ! (cd "$(dirname "$file")" && shellcheck -x "$(basename "$file")") >/dev/null 2>&1; then
                warn "  shellcheck failed: $file"
                failures=$(( failures + 1 ))
            fi
        done < <(find "$CONFIG_HOME/hypr/scripts" "$CONFIG_HOME/noctalia/hooks" \
                      "$CONFIG_HOME/sddm" -name '*.sh' -print0 2>/dev/null)
    else
        warn "shellcheck not installed; skipping shell lint"
    fi

    log "validating Noctalia config"
    if command -v noctalia >/dev/null && ! noctalia config validate >/dev/null 2>&1; then
        warn "  noctalia config validate reported problems"
        failures=$(( failures + 1 ))
    fi

    if hyprctl version >/dev/null 2>&1; then
        log "reloading Hyprland"
        run hyprctl reload
        local errors
        errors="$(hyprctl configerrors 2>/dev/null)"
        if [[ -n "$errors" ]]; then
            warn "  config errors: $errors"
            failures=$(( failures + 1 ))
        fi
    fi

    if (( failures )); then
        die "$failures verification failure(s)"
    fi
    log "all checks passed"
}

#--- Main -------------------------------------------------------------------

main() {
    preflight
    install_packages
    link_configs
    setup_host
    link_host_files
    install_system_files
    setup_state
    enable_services
    setup_sddm
    render_theme
    verify

    log "done."
    if (( CHECK_ONLY )); then
        log "this was --check; nothing was modified"
    else
        log "log out and back in to start the session."
        log "note: noctalia-shell (v4) is left installed as a rollback path."
    fi
}

main "$@"
