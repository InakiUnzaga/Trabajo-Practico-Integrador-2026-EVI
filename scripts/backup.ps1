# Boton de rescate (1/2) - version Windows PowerShell
# Genera un dump de la base en .\backups\
# Uso: .\scripts\backup.ps1
#
# Nota: no se usa $ErrorActionPreference = "Stop" porque PowerShell 5.1 trata como
# error los mensajes de progreso que docker escribe en stderr. Se controla $LASTEXITCODE.
Set-Location (Join-Path $PSScriptRoot "..")

docker compose --profile tools run --rm backup
if ($LASTEXITCODE -ne 0) { Write-Host "ERROR: fallo el backup (codigo $LASTEXITCODE)"; exit $LASTEXITCODE }

Write-Host ""
Write-Host "Dumps disponibles:"
Get-ChildItem backups\*.sql | Format-Table Name, Length, LastWriteTime
