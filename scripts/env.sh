#!/usr/bin/env bash
# Shared configuration for KatanaPIM development scripts.
# All values can be overridden via environment variables.

export MSSQL_PASSWORD="${MSSQL_PASSWORD:-KatanaPimTestPassword42}"
export MSSQL_PORT="${MSSQL_PORT:-1433}"
export MSSQL_CONTAINER="${MSSQL_CONTAINER:-katana-mssql}"
export MSSQL_IMAGE="${MSSQL_IMAGE:-mcr.microsoft.com/mssql/server:2022-CU17-ubuntu-22.04}"
export SQLCMD="/opt/mssql-tools18/bin/sqlcmd"
