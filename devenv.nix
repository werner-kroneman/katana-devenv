{ pkgs, lib, config, ... }:

let
  mssql-password = "KatanaPimTestPassword42";
  mssql-port = 1433;
  elasticsearch-port = 9200;

  bcp = pkgs.callPackage ./packages/mssql-bcp.nix {};

  projectRoot = builtins.getEnv "KATANA_PROJECT_ROOT";
  hasProjectRoot = projectRoot != "";

  # Derive all paths from project root
  webProject = "${projectRoot}/Presentation/Katana.Web/Katana.Web.csproj";
  processingProject = "${projectRoot}/Presentation/Katana.Processing/Katana.Processing.csproj";
  frontendDir = "${projectRoot}/Presentation/Katana.Web";
  testProject = "${projectRoot}/Tests/Katana.UnitTests/Katana.UnitTests.csproj";

  # Optional backup
  backupUrl = builtins.getEnv "KATANA_BACKUP_URL";
  backupSha256 = builtins.getEnv "KATANA_BACKUP_SHA256";
  hasBackup = backupUrl != "" && backupSha256 != "";

  katana-backup = if hasBackup then builtins.fetchurl {
    url = backupUrl;
    sha256 = backupSha256;
  } else null;

  scriptsDir = toString ./.;
  isTesting = config.devenv.isTesting;
in
{
  cachix.enable = false;

  packages = [
    pkgs.dotnet-sdk_10
    pkgs.yarn
    pkgs.nodejs
    pkgs.husky
    bcp
  ];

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

      # Apply devenv patches (allows env vars to override appsettings.json, adds .gitignore entries)
      if git -C "${projectRoot}" apply --check "${scriptsDir}/patches/env-vars-config.patch" 2>/dev/null; then
        git -C "${projectRoot}" apply "${scriptsDir}/patches/env-vars-config.patch"
        echo "Applied env-vars-config.patch"
      fi
    ''}
    export PATH="${scriptsDir}/scripts:$PATH"
  '';

  # MSSQL via Docker
  processes.mssql = lib.mkIf (!isTesting) {
    exec = "docker run --rm --name katana-mssql -e 'ACCEPT_EULA=Y' -e 'MSSQL_SA_PASSWORD=${mssql-password}' -p ${toString mssql-port}:1433 mcr.microsoft.com/mssql/server:2022-CU17-ubuntu-22.04";
  };

  # Elasticsearch
  services.elasticsearch.enable = !isTesting;
  services.elasticsearch.package = pkgs.elasticsearch7;

  # Frontend build
  processes.frontend-build = lib.mkIf (!isTesting && hasProjectRoot) {
    exec = ''
      cd "${frontendDir}"
      echo "Installing frontend dependencies..."
      yarn install --frozen-lockfile
      echo "Building frontend assets..."
      yarn build
      echo "Frontend build complete."
    '';
  };

  # Web process
  processes.web = lib.mkIf (!isTesting && hasProjectRoot) {
    exec = "dotnet run --project ${webProject}";
  };

  # Processing service
  processes.processing = lib.mkIf (!isTesting && hasProjectRoot) {
    exec = "dotnet run --project ${processingProject}";
  };

  # Tasks
  tasks."mssql:setup".exec = ''
    echo "Setting up MSSQL database..."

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

  # Unit tests
  enterTest = lib.optionalString hasProjectRoot ''
    dotnet test "${testProject}"
  '';

  # Integration test script
  scripts.integration-test.exec = ''
    exec "${scriptsDir}/scripts/integration-test.sh" "$@"
  '';
}
