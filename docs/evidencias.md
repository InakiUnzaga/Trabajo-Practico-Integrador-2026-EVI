# Evidencias del despliegue

Cada prueba registra **acción, resultado esperado, resultado observado y conclusión**.
Las pruebas 1 a 6 son de la parte de A (app, imagen, persistencia y recuperación) y se hicieron en la
PC de desarrollo (Windows 10, Docker 29.8, Compose v5.5) el 28/11/2026. Las pruebas de red, proxy,
réplicas y despliegue en otra computadora las agrega B.

Capturas en `docs/img/`. Nombre sugerido: `NN-descripcion.png` (por ejemplo `01-compose-ps.png`).

| # | Acción | Esperado | Observado | Conclusión |
|---|---|---|---|---|
| 1 | `docker compose up -d --build --wait` y `docker compose ps` | 2 contenedores: `db` *healthy* y `web` en marcha, `web` publicando 8080 | `db` *Up (healthy)*, `web` *Up*; solo `web` publica puerto (`0.0.0.0:8080->8000/tcp`) | El proyecto arranca con un solo comando y el healthcheck de la DB funciona |
| 2 | `curl localhost:8080/health` | `{"status":"ok", ...}` | `{"host":"d03c3130973d","status":"ok"}` | La app llega a la base de datos por el nombre DNS `db` |
| 3 | Cargar 3 mensajes desde el formulario | La página muestra "3 mensaje(s)" | "3 mensaje(s) guardados en PostgreSQL" | La escritura en la DB funciona |
| 4 | `docker compose exec web id` | Usuario sin privilegios | `uid=1000(app) gid=1000(app)` | La app no corre como root |
| 5 | Persistencia: `docker compose down` y luego `up -d --wait` | Los 3 mensajes siguen | Antes: 3 mensajes. Después: 3 mensajes | El volumen `pgdata` **conserva** los datos al recrear los contenedores |
| 6 | Recuperación: `backup`, luego `docker compose down -v`, `up -d --wait`, `restore` | Tras `down -v` la app está vacía; tras `restore` vuelven todos los mensajes | 3 → 0 → 3 filas ("Esperado: 3 filas / Observado: 3 filas / Tiempo: 2 s"), incluido un mensaje con tildes y ñ | Los datos se **recuperan** aunque se pierda el volumen. La recuperación se verifica sola |
| 7 | _[B: pruebas de redes, proxy y réplicas]_ | | | |
| 8 | **Otra computadora**: el compañero clona el repo y sigue solo el README | La app funciona en `http://localhost:8080` sin pasos extra | _[completar: SO, versión de Docker, tiempo, qué tuvo que ajustar]_ | _[completar]_ |
| 9 | **Recuperación en otra computadora**: copiar un `dump_*.sql` y su `.filas` a `backups/` y correr `restore` | Aparecen los mensajes de la PC original | _[completar]_ | _[completar]_ |

## Problemas encontrados durante el desarrollo

| Problema | Diagnóstico | Solución |
|---|---|---|
| `docker compose config` advertía que `f` y `filas` no estaban definidas | Compose interpreta `$variable` en el `compose.yaml` antes de pasarlo al contenedor | Escapar como `$$f` y `$$filas` en el comando del servicio `backup` |
| `restore.sh` en Git Bash: `psql: error: C:/Users/.../Temp/restore.sql: No such file or directory` | Git Bash convierte las rutas tipo `/tmp/...` en rutas de Windows al pasarlas a `docker.exe` | Pasar el dump por stdin (`psql ... < "$dump"`) en lugar de copiarlo y usar `-f` |
| `backup.ps1` terminaba con `NativeCommandError` aunque el backup se había creado | PowerShell 5.1 trata como error lo que Docker escribe en stderr (mensajes de progreso) | Quitar `$ErrorActionPreference = "Stop"` y controlar `$LASTEXITCODE` |

## Comandos para repetir las pruebas

```bash
docker compose ps
curl -s localhost:8080/health
docker compose exec -T web id
docker compose down && docker compose up -d --wait
./scripts/backup.sh && docker compose down -v && docker compose up -d --wait && ./scripts/restore.sh
```
