#!/usr/bin/env bash
# Region screenshot straight into swappy for annotation.
#
# The save-and-copy path is Noctalia's (`noctalia msg screenshot-region`,
# governed by [shell.screenshot] in ~/.config/noctalia/shell.toml). Noctalia's
# pipe_to_command is a single global policy rather than a per-call option, so
# the annotate path stays here.
set -euo pipefail

region="$(slurp)" || exit 0   # empty selection or Escape: nothing to do
grim -g "$region" - | swappy -f -
