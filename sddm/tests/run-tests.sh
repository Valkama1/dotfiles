#!/usr/bin/env bash
# Unit-test the SDDM theme's QML components outside the greeter.
#
# The Qt6 tools are NOT the ones on $PATH - those are Qt5 (5.15.19) and cannot
# load Qt6 components. Qt also swallows all console output unless
# QT_ASSUME_STDERR_HAS_CONSOLE is set, which makes a broken run look empty.
set -euo pipefail

HERE="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
readonly HERE
readonly THEME_DIR="$HERE/../themes/noctalia-sddm"
readonly QT6_BIN=/usr/lib/qt6/bin

export QT_QPA_PLATFORM=offscreen
export QT_ASSUME_STDERR_HAS_CONSOLE=1

log() { printf '\033[1;34m::\033[0m %s\n' "$*"; }

log "testing the config-precedence helpers"
"$HERE/tst_conf-lib.sh"

log "linting QML"
# Main.qml doesn't exist yet (added in Task 10); until then, lint Components
# only. Restore "$THEME_DIR/Main.qml" to this line in Task 10.
"$QT6_BIN/qmllint" "$THEME_DIR"/Components/*.qml

log "running component tests"
"$QT6_BIN/qmltestrunner" -input "$HERE"
