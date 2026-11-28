# Libro de visitas con Docker Compose

Trabajo práctico integrador — Entornos Virtualizados (TUTI, UTN Santa Fe), 2026.

**Integrantes:** _[Nombre A]_ y _[Nombre B]_

## ¿Qué es y para qué sirve?

Una aplicación web mínima de **libro de visitas**: cualquier persona entra, deja su nombre y un
mensaje, y ve los mensajes anteriores. Los mensajes se guardan en **PostgreSQL**, por lo que el
proyecto sirve para mostrar, con datos reales y visibles, cómo se conservan y recuperan los datos
de un servicio en contenedores.

Servicios definidos en `compose.yaml`:

- **web** — la aplicación en Python (Flask + gunicorn), construida con un **Dockerfile propio**.
- **db** — PostgreSQL 16 con un **volumen nombrado** para los datos.
- **backup** — un servicio bajo demanda (perfil `tools`) que hace `pg_dump` hacia la carpeta `./backups/` del host (bonus *botón de rescate*).

## Requisitos

- Docker Desktop (Windows/Mac) o Docker Engine (Linux) con **Compose v2** (`docker compose version`).
  Probado con Docker 29.x y Compose v5.x.
- Git.
- Nada más: no hace falta tener Python ni PostgreSQL instalados.

## Despliegue (4 pasos)

```bash
git clone https://github.com/USUARIO/REPO.git
cd REPO
cp .env.example .env          # en PowerShell: Copy-Item .env.example .env
docker compose up -d --build --wait
```

Abrí <http://localhost:8080>. Si el puerto 8080 está ocupado, cambiá `APP_PORT` en `.env`.

> `.env.example` trae valores **ficticios** de prueba. Para un despliegue real editá `.env` y
> cambiá al menos `POSTGRES_PASSWORD`. El archivo `.env` está en `.gitignore` y no se sube al repo.

Comprobaciones rápidas:

```bash
docker compose ps                     # db en estado "healthy" y web en marcha
curl -s localhost:8080/health         # {"host":"<contenedor>","status":"ok"}
```

Para detener: `docker compose down` (conserva los datos) o `docker compose down -v` (borra también el volumen).

## Datos persistentes

- **Volumen nombrado `pgdata`** para `/var/lib/postgresql/data`. Se eligió volumen nombrado y no
  bind mount porque Docker lo administra con los permisos correctos para el usuario `postgres`, y en
  Windows/Mac evita los problemas de rendimiento y permisos del sistema de archivos compartido.
- **Bind mount `./backups/`** para los dumps, justamente porque queremos que queden en el host y se
  puedan copiar a otra computadora.

## Persistencia y recuperación

Dos cosas distintas que el proyecto demuestra:

**1. Conservar** (los datos sobreviven a recrear los contenedores):

```bash
# cargar 2 o 3 mensajes desde el navegador, luego:
docker compose down
docker compose up -d --wait
# los mensajes siguen ahí: viven en el volumen pgdata, no en el contenedor
```

**2. Recuperar** (volver a tener los datos aunque se pierda el volumen, o en otra PC):

```bash
./scripts/backup.sh              # Windows: .\scripts\backup.ps1
docker compose down -v           # borra TODO, incluido el volumen
docker compose up -d --wait      # la app arranca vacía
./scripts/restore.sh             # Windows: .\scripts\restore.ps1
# los mensajes vuelven; el script compara filas esperadas vs. observadas
```

Para recuperar **en otra computadora**: clonar el repo, copiar el archivo `backups/dump_*.sql`
(y su `.filas`) a la carpeta `backups/`, levantar y correr `restore`.

### Botón de rescate (bonus)

- `scripts/backup.sh` / `backup.ps1`: ejecuta el servicio `backup` (misma imagen `postgres:16.16` que
  la DB, así `pg_dump` es compatible). Genera `backups/dump_FECHA.sql` y un archivo `.filas` con la
  cantidad de filas de `mensajes` en ese momento.
- `scripts/restore.sh` / `restore.ps1`: levanta la DB si hace falta, le pasa el dump a
  `psql -v ON_ERROR_STOP=1` dentro del contenedor, cuenta las filas y **compara con lo esperado**.
  Imprime el tiempo que tardó y termina con error si no coincide.

Salida esperada del restore:

```
==> Restaurando backups/dump_AAAAMMDD_HHMMSS.sql (filas esperadas: 3)
==> Esperado: 3 filas | Observado: 3 filas | Tiempo: 2 s
RESULTADO: OK, la recuperación coincide con el backup.
```

> En Windows, si PowerShell bloquea los scripts, ejecutarlos con
> `powershell -ExecutionPolicy Bypass -File .\scripts\restore.ps1`.

**Límites del respaldo** (lo que se puede perder): todo lo escrito *después* del último dump. Es un
backup lógico puntual, no continuo. Hay que ejecutarlo a mano (o agendarlo). Los dumps quedan sin
cifrar en el host. Mejora posible: un servicio que haga el dump cada N horas y rote los archivos
viejos, o usar la replicación/WAL archiving de PostgreSQL.

## Documentación de la entrega

- [docs/evidencias.md](docs/evidencias.md) — pruebas realizadas: acción, esperado, observado, conclusión.
- [docs/bitacora.md](docs/bitacora.md) — bitácora de uso de IA (una decisión por integrante).
- [docs/autoevaluacion.md](docs/autoevaluacion.md) — rúbrica autoevaluada con evidencias (V1 y V2).

## Estructura del repositorio

```
app/            app.py, requirements.txt, Dockerfile (imagen propia)
scripts/        backup.sh/.ps1 y restore.sh/.ps1 (botón de rescate)
docs/           evidencias, bitácora, autoevaluación, capturas
backups/        dumps generados (ignorados por git)
compose.yaml    definición de servicios y volúmenes
.env.example    variables de entorno con valores ficticios
```
