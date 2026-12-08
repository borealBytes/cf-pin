#!/usr/bin/env bash
# Thin wrapper so `git clone && ./install.sh` keeps working.
# The real installer lives with the skill, so a hub-installed skill is
# self-contained as well.
set -euo pipefail
exec "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/skills/cf-pin/scripts/install.sh" "$@"
