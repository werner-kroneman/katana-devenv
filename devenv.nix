{ pkgs, lib, config, ... }:

let
  mssql-password = "KatanaPimTestPassword42";
  mssql-port = 1433;
  elasticsearch-port = 9200;

  bcp = pkgs.callPackage ./packages/mssql-bcp.nix {};

  # Project root is passed via KATANA_PROJECT_ROOT environment variable
  projectRoot = builtins.getEnv "KATANA_PROJECT_ROOT";
  hasProjectRoot = projectRoot != "";

  # Optional: fetch backup if KATANA_BACKUP_URL is set
  backupUrl = builtins.getEnv "KATANA_BACKUP_URL";
  backupSha256 = builtins.getEnv "KATANA_BACKUP_SHA256";
  hasBackup = backupUrl != "" && backupSha256 != "";

  katana-backup = if hasBackup then builtins.fetchurl {
    url = backupUrl;
    sha256 = backupSha256;
  } else null;

  # Project-specific processes (set via env vars)
  webProject = builtins.getEnv "KATANA_WEB_PROJECT";
  processingProject = builtins.getEnv "KATANA_PROCESSING_PROJECT";
  frontendDir = builtins.getEnv "KATANA_FRONTEND_DIR";
  testProject = builtins.getEnv "KATANA_TEST_PROJECT";

  hasWebProject = webProject != "";
  hasProcessingProject = processingProject != "";
  hasFrontendDir = frontendDir != "";
  hasTestProject = testProject != "";

  scriptsDir = toString ./.;
in
{
  cachix.enable = false;

  # https://devenv.sh/basics/
  packages = [
    pkgs.dotnet-sdk_10
    pkgs.yarn
    pkgs.nodejs
    pkgs.husky
    bcp
  ];

  # Environment variables
  env = {
    ASPNETCORE_ENVIRONMENT = "Development";
    ELASTICSEARCH_URL = "http://localhost:${toString elasticsearch-port}/";
    TENANT_PUBLIC_URL = "http://localhost:5000";
    IS_LOCAL_DEVELOPMENT = "true";
  } // lib.optionalAttrs hasProjectRoot {
    KATANA_PROJECT_ROOT = projectRoot;
    UserContentFolder = "${projectRoot}/Presentation/Katana.Web/local_data";
  } // lib.optionalAttrs hasBackup {
    KATANA_BACKUP_PATH = "${katana-backup}";
  };

  enterShell = ''
    ${lib.optionalString hasProjectRoot ''
      mkdir -p "${projectRoot}/Presentation/Katana.Web/local_data"
    ''}
    export PATH="${scriptsDir}/scripts:$PATH"
  '';

  # MSSQL via Docker
  processes.mssql.exec = "docker run --rm --name katana-mssql -e 'ACCEPT_EULA=Y' -e 'MSSQL_SA_PASSWORD=${mssql-password}' -p ${toString mssql-port}:1433 mcr.microsoft.com/mssql/server:2022-CU17-ubuntu-22.04";
  processes.mssql.enable = !config.devenv.isTesting;
  processes.mssql-setup.enable = !config.devenv.isTesting;

  # Elasticsearch
  services.elasticsearch.enable = !config.devenv.isTesting;
  services.elasticsearch.package = pkgs.elasticsearch7;

  # Frontend build (if configured)
  processes.frontend-build.enable = !config.devenv.isTesting && hasFrontendDir;
  processes.frontend-build.exec = lib.optionalString hasFrontendDir ''
    cd "${frontendDir}"
    echo "Installing frontend dependencies..."
    yarn install --frozen-lockfile
    echo "Building frontend assets..."
    yarn build
    echo "Frontend build complete."
  '';

  # Web process (if configured)
  processes.web.enable = !config.devenv.isTesting && hasWebProject;
  processes.web.exec = lib.optionalString hasWebProject "dotnet run --project ${webProject}";

  # Processing service (if configured)
  processes.processing.enable = !config.devenv.isTesting && hasProcessingProject;
  processes.processing.exec = lib.optionalString hasProcessingProject "dotnet run --project ${processingProject}";

  # Scripts
  scripts.mssql-setup.exec = ''
    echo "Setting up MSSQL database..."

    # Wait for MSSQL to be ready
    echo "Waiting for MSSQL to be ready..."
    until docker exec katana-mssql /opt/mssql-tools18/bin/sqlcmd -S localhost -U sa -P "${mssql-password}" -C -Q "SELECT 1" &> /dev/null; do
      echo "MSSQL is still starting up..."
      sleep 2
    done

    echo "MSSQL is ready. Creating KatanaPIM database if it doesn't exist..."
    docker exec katana-mssql /opt/mssql-tools18/bin/sqlcmd -S localhost -U sa -P "${mssql-password}" -C -Q "IF NOT EXISTS (SELECT name FROM sys.databases WHERE name = N'KatanaPIM') CREATE DATABASE KatanaPIM"

    if [ -n "''${KATANA_BACKUP_PATH:-}" ]; then
      echo "Restoring KatanaPIM database from backup..."
      docker exec katana-mssql mkdir -p /var/opt/mssql/backup
      docker cp "$KATANA_BACKUP_PATH" katana-mssql:/var/opt/mssql/backup/data.bak
      docker exec katana-mssql /opt/mssql-tools18/bin/sqlcmd -S localhost -U sa -P "${mssql-password}" -C -Q "RESTORE DATABASE [KatanaPIM] FROM DISK='/var/opt/mssql/backup/data.bak' WITH REPLACE"
    fi

    echo "Database setup complete."
  '';

  processes.mssql-setup.exec = "mssql-setup";

  # Unit tests
  enterTest = lib.optionalString hasTestProject ''
    dotnet test "${testProject}"
  '';

  # Integration test script
  scripts.integration-test.exec = ''
    exec "${scriptsDir}/scripts/integration-test.sh" "$@"
  '';
}
