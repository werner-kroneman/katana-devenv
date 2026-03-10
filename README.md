# katana-devenv

Shared Nix/devenv/direnv development environment for Katana projects.

## Usage

In your project, create a `.envrc` file:

```bash
# Point to this devenv repo
export KATANA_DEVENV_DIR="$HOME/workspace/katana-devenv"

# Project configuration
export KATANA_PROJECT_ROOT="$PWD"

# Optional: Database backup
# export KATANA_BACKUP_URL="https://file.katanapim.com/dev/savannah_katanapim.bak"
# export KATANA_BACKUP_SHA256="0ngjx8hjg2dididby4i40yz60qmcmsxcrwf0yk3gnh7cpxiy6clx"

# Optional: Project-specific paths
export KATANA_WEB_PROJECT="$PWD/Presentation/Katana.Web/Katana.Web.csproj"
export KATANA_PROCESSING_PROJECT="$PWD/Presentation/Katana.Processing/Katana.Processing.csproj"
export KATANA_FRONTEND_DIR="$PWD/Presentation/Katana.Web"
export KATANA_TEST_PROJECT="$PWD/Tests/Katana.UnitTests/Katana.UnitTests.csproj"

# Activate devenv from external directory
cd "$KATANA_DEVENV_DIR"
eval "$(devenv direnvrc)" 2>/dev/null || true
use devenv
cd - > /dev/null
```

Then run `direnv allow`.

## Commands

Once in the environment:

- `devenv up` - Start all services (MSSQL, Elasticsearch, web app, processing)
- `devenv test` - Run unit tests
- `integration-test` - Run integration tests with ephemeral MSSQL

## Environment Variables

| Variable | Description |
|----------|-------------|
| `KATANA_PROJECT_ROOT` | Root directory of the consuming project (required) |
| `KATANA_BACKUP_URL` | URL to database backup file (optional) |
| `KATANA_BACKUP_SHA256` | SHA256 of backup file (required if URL set) |
| `KATANA_WEB_PROJECT` | Path to web .csproj (enables web process) |
| `KATANA_PROCESSING_PROJECT` | Path to processing .csproj (enables processing process) |
| `KATANA_FRONTEND_DIR` | Path to frontend directory (enables frontend build) |
| `KATANA_TEST_PROJECT` | Path to test .csproj (for `devenv test`) |

## Packages Provided

- .NET SDK 10
- Node.js + Yarn
- Husky
- MSSQL bcp tool
- Elasticsearch 7 (as a service)
