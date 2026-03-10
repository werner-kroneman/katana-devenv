#!/usr/bin/env bash
# Source this from your project's .envrc

export KATANA_PROJECT_ROOT="$PWD"
export KATANA_DEVENV_DIR="${KATANA_DEVENV_DIR:-$HOME/workspace/katana-devenv}"

# Auto-detect project paths if they exist
[[ -f "$PWD/Presentation/Katana.Web/Katana.Web.csproj" ]] && \
  export KATANA_WEB_PROJECT="$PWD/Presentation/Katana.Web/Katana.Web.csproj"

[[ -f "$PWD/Presentation/Katana.Processing/Katana.Processing.csproj" ]] && \
  export KATANA_PROCESSING_PROJECT="$PWD/Presentation/Katana.Processing/Katana.Processing.csproj"

[[ -d "$PWD/Presentation/Katana.Web/frontend" ]] && \
  export KATANA_FRONTEND_DIR="$PWD/Presentation/Katana.Web"

[[ -f "$PWD/Tests/Katana.UnitTests/Katana.UnitTests.csproj" ]] && \
  export KATANA_TEST_PROJECT="$PWD/Tests/Katana.UnitTests/Katana.UnitTests.csproj"

# Database backup (can override via environment)
export KATANA_BACKUP_URL="${KATANA_BACKUP_URL:-https://file.katanapim.com/dev/savannah_katanapim.bak}"
export KATANA_BACKUP_SHA256="${KATANA_BACKUP_SHA256:-0ngjx8hjg2dididby4i40yz60qmcmsxcrwf0yk3gnh7cpxiy6clx}"

# Activate devenv
cd "$KATANA_DEVENV_DIR"
eval "$(devenv direnvrc)" 2>/dev/null || true
use devenv
cd - > /dev/null
