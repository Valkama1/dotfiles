# shellcheck shell=bash
# Shared helpers for reading SDDM's merged configuration.
# Sourced by setup.sh and uninstall.sh; not executable on its own.
#
# sddm.conf(5): "Configuration loads all files in the configuration directories
# followed by the configuration file in the order listed below with the latter
# having highest precedence."
#
#     /usr/lib/sddm/sddm.conf.d/*.conf   system defaults
#     /etc/sddm.conf.d/*.conf            local drop-ins
#     /etc/sddm.conf                     legacy local file, HIGHEST precedence
#
# The legacy file is the trap: a Current= that another theme's installer left
# in /etc/sddm.conf silently outranks every drop-in, including ours.

# Print the [Theme] Current value set in one file, or nothing.
# Section-aware, so a Current= under some other section is ignored.
sddm_theme_in() {
    local file="$1"
    [[ -r "$file" ]] || return 0
    awk '
        /^[[:space:]]*[;#]/ { next }
        /^[[:space:]]*\[/ {
            section = $0
            gsub(/^[[:space:]]*\[[[:space:]]*|[[:space:]]*\].*$/, "", section)
            next
        }
        section == "Theme" && /^[[:space:]]*Current[[:space:]]*=/ {
            sub(/^[[:space:]]*Current[[:space:]]*=[[:space:]]*/, "")
            sub(/[[:space:]]+$/, "")
            value = $0
        }
        END { if (value != "") print value }
    ' "$file"
}

# Print the theme SDDM will actually load, or nothing if none is set.
# $1 optionally roots the search elsewhere, so tests can use a fixture tree.
sddm_effective_theme() {
    local root="${1:-}" file value found=""
    for file in "$root/usr/lib/sddm/sddm.conf.d/"*.conf \
                "$root/etc/sddm.conf.d/"*.conf \
                "$root/etc/sddm.conf"; do
        [[ -f "$file" ]] || continue    # skips missing files and unmatched globs
        value="$(sddm_theme_in "$file")"
        if [[ -n "$value" ]]; then
            found="$value"
        fi
    done
    printf '%s' "$found"
}
