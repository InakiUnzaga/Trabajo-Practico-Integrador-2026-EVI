#!/usr/bin/env bash
# Boton de rescate (1/2): genera un dump de la base en ./backups/
# Uso: ./scripts/backup.sh
set -euo pipefail
cd "$(dirname "$0")/.."
docker compose --profile tools run --rm backup
echo
echo "Dumps disponibles:"
ls -lh backups/*.sql
