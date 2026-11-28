# Boton de rescate (2/2) - version Windows PowerShell
# Restaura el ultimo dump (o el indicado) y VERIFICA que la cantidad de filas
# coincide con la registrada al hacer el backup.
# Uso: .\scripts\restore.ps1 [backups\dump_YYYYMMDD_HHMMSS.sql]
#
# Nota: se controla $LASTEXITCODE en lugar de $ErrorActionPreference = "Stop"
# porque PowerShell 5.1 trata como error el progreso que docker escribe en stderr.
param([string]$Dump)
Set-Location (Join-Path $PSScriptRoot "..")

# Leer usuario y base desde .env
$vars = @{}
Get-Content .env | Where-Object { $_ -match '^\s*([^#][^=]*)=(.*)$' } | ForEach-Object {
    $vars[$Matches[1].Trim()] = $Matches[2].Trim()
}
$user = $vars["POSTGRES_USER"]; $db = $vars["POSTGRES_DB"]

if (-not $Dump) {
    $ultimo = Get-ChildItem backups\*.sql -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if (-not $ultimo) { Write-Host "ERROR: no hay dumps en backups\. Corre primero .\scripts\backup.ps1"; exit 1 }
    $Dump = $ultimo.FullName
}
if (-not (Test-Path $Dump)) { Write-Host "ERROR: no existe $Dump"; exit 1 }
$esperado = "?"
if (Test-Path "$Dump.filas") { $esperado = (Get-Content "$Dump.filas").Trim() }

Write-Host "==> Restaurando $Dump (filas esperadas: $esperado)"
$inicio = Get-Date

docker compose up -d --wait db
if ($LASTEXITCODE -ne 0) { Write-Host "ERROR: no se pudo levantar la base de datos"; exit 1 }

# Copiar el dump al contenedor y ejecutarlo (se corta ante el primer error SQL)
docker compose cp "$Dump" db:/tmp/restore.sql
if ($LASTEXITCODE -ne 0) { Write-Host "ERROR: no se pudo copiar el dump"; exit 1 }
docker compose exec -T db psql -v ON_ERROR_STOP=1 -q -U $user -d $db -f /tmp/restore.sql
if ($LASTEXITCODE -ne 0) { Write-Host "RESULTADO: FALLO al ejecutar el dump."; exit 1 }

$observado = "$(docker compose exec -T db psql -tA -U $user -d $db -c 'SELECT count(*) FROM mensajes')".Trim()

$seg = [int]((Get-Date) - $inicio).TotalSeconds
Write-Host "==> Esperado: $esperado filas | Observado: $observado filas | Tiempo: $seg s"
if ($esperado -eq $observado) {
    Write-Host "RESULTADO: OK, la recuperacion coincide con el backup."
} else {
    Write-Host "RESULTADO: FALLO, la cantidad de filas no coincide."; exit 1
}
