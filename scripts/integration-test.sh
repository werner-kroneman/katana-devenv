#!/usr/bin/env bash
# Run integration tests with an ephemeral MSSQL container on a random port.
# Usage: ./integration-test.sh [DOTNET_TEST_ARGS...]
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/env.sh"

# Use KATANA_PROJECT_ROOT if set, otherwise try to detect
if [[ -z "${KATANA_PROJECT_ROOT:-}" ]]; then
  echo "Error: KATANA_PROJECT_ROOT not set. Set it in your .envrc or environment."
  exit 1
fi

REPO_ROOT="$KATANA_PROJECT_ROOT"

# 1. Grab a free port so we can run alongside other MSSQL instances.
TEST_PORT=$(comm -23 <(seq 49152 65535 | sort) <(ss -Htan | awk '{print $4}' | rev | cut -d: -f1 | rev | sort -u) | shuf -n1)
CONTAINER_NAME="${MSSQL_CONTAINER}-test-${TEST_PORT}"

# 2. Create a temp content directory for this run.
TEST_CONTENT_DIR=$(mktemp -d /tmp/katana-integration-tests.XXXXXX)
mkdir -p "$TEST_CONTENT_DIR"/{attachments,export,feeds,import,images/thumbs,uploaded,temp}

# 3. Start a dedicated MSSQL container for integration tests.
echo "Starting MSSQL for integration tests on port $TEST_PORT..."
docker run -d --rm --name "$CONTAINER_NAME" \
  -e 'ACCEPT_EULA=Y' \
  -e "MSSQL_SA_PASSWORD=${MSSQL_PASSWORD}" \
  -p "${TEST_PORT}:1433" \
  "$MSSQL_IMAGE"

cleanup() {
  echo "Stopping $CONTAINER_NAME container..."
  docker stop "$CONTAINER_NAME" 2>/dev/null || true
  echo "Cleaning up $TEST_CONTENT_DIR..."
  rm -rf "$TEST_CONTENT_DIR"
}
trap cleanup EXIT

echo "Waiting for MSSQL to be ready..."
until docker exec "$CONTAINER_NAME" "$SQLCMD" \
  -S localhost -U sa -P "$MSSQL_PASSWORD" -C -Q "SELECT 1" &> /dev/null; do
  sleep 2
done

echo "Creating integration test database..."
docker exec "$CONTAINER_NAME" "$SQLCMD" \
  -S localhost -U sa -P "$MSSQL_PASSWORD" -C \
  -Q "IF NOT EXISTS (SELECT name FROM sys.databases WHERE name = N'katanapimdotnet_integration_tests') CREATE DATABASE katanapimdotnet_integration_tests"

# 4. Build the test project.
dotnet build "$REPO_ROOT/Tests/Katana.IntegrationTests/Katana.IntegrationTests.csproj" --nologo -v q

# 5. Run integration tests with config injected via environment variables.
#    These override appsettings.json and user-secrets — no file mutation needed.
export ConnectionStrings__IntegrationTestsConnectionString="Data Source=tcp:localhost,${TEST_PORT};Initial Catalog=katanapimdotnet_integration_tests;Integrated Security=False;User ID=sa;Password=${MSSQL_PASSWORD};MultipleActiveResultSets=true;TrustServerCertificate=True;Connection Timeout=10"
export UserContentFolder="$TEST_CONTENT_DIR"

dotnet test "$REPO_ROOT/Tests/Katana.IntegrationTests/Katana.IntegrationTests.csproj" --no-build \
  --logger "console;verbosity=normal" "$@"
