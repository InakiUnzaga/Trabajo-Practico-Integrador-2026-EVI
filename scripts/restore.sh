#!/usr/bin/env bash
# Botón de rescate (2/2): restaura el último dump (o el indicado) y VERIFICA
# que la cantidad de filas coincide con la registrada al hacer el backup.
# Uso: ./scripts/restore.sh [backups/dump_YYYYMMDD_HHMMSS.sql]
set -euo pipefail
cd "$(dirname "$0")/.."

set -a; source .env; set +a

dump="${1:-$(ls -t backups/*.sql 2>/dev/null | head -n1 || true)}"
if [ -z "$dump" ] || [ ! -f "$dump" ]; then
  echo "ERROR: no hay dumps en backups/. Corré primero ./scripts/backup.sh"; exit 1
fi
esperado="$(cat "$dump.filas" 2>/dev/null || echo '?')"

echo "==> Restaurando $dump (filas esperadas: $esperado)"
inicio=$(date +%s)

docker compose up -d --wait db
# El dump se pasa por stdin al psql del contenedor (no hace falta copiarlo)
docker compose exec -T db psql -v ON_ERROR_STOP=1 -q -U "$POSTGRES_USER" -d "$POSTGRES_DB" < "$dump"
observado="$(docker compose exec -T db psql -tA -U "$POSTGRES_USER" -d "$POSTGRES_DB" -c 'SELECT count(*) FROM mensajes' | tr -d '[:space:]')"

fin=$(date +%s)
echo "==> Esperado: $esperado filas | Observado: $observado filas | Tiempo: $((fin - inicio)) s"
if [ "$esperado" = "$observado" ]; then
  echo "RESULTADO: OK, la recuperación coincide con el backup."
else
  echo "RESULTADO: FALLO, la cantidad de filas no coincide."; exit 1
fi
