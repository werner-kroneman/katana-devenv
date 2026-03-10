#!/usr/bin/env bash
# Source this from your project directory:
#   source ~/workspace/katana-devenv/activate.sh

export KATANA_PROJECT_ROOT="$PWD"
export KATANA_BACKUP_URL="${KATANA_BACKUP_URL:-https://file.katanapim.com/dev/savannah_katanapim.bak}"
export KATANA_BACKUP_SHA256="${KATANA_BACKUP_SHA256:-0ngjx8hjg2dididby4i40yz60qmcmsxcrwf0yk3gnh7cpxiy6clx}"

_devenv_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
eval "$(cd "$_devenv_dir" && devenv print-dev-env)"
unset _devenv_dir
