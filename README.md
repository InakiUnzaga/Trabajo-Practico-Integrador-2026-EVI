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
## Arquitectura

El diagrama completo está en [`docs/diagrama.md`](docs/diagrama.md) (Mermaid, GitHub lo renderiza).

El proyecto usa dos redes de Docker con roles distintos:

| Red | Quién está conectado | Para qué |
|---|---|---|
| `frontend` | `proxy`, `web` | El proxy atiende las peticiones y las reenvía a `web` |
| `backend` (`internal: true`) | `web`, `db`, `backup` | Acceso a la base de datos; sin salida a internet |

- El **único puerto publicado en el host** es el del `proxy`: `8080` a `80` (se cambia con `APP_PORT` en `.env`).
- `web` expone `8000/tcp` solo dentro de Docker, y `db` no expone nada.
- El `proxy` está solo en `frontend`: llega a `web`, pero no a `db`.

**¿Por qué `db` no publica ningún puerto?** Nada fuera de Docker necesita hablar con la base: solo `web` (para la aplicación) y `backup` (para los respaldos), y ambos están en `backend`. Si no se publica el puerto, no hay forma de llegar a la DB desde el host ni desde la red local.

El backup funciona igual, porque entra por `backend`:

```bash
docker compose --profile tools run --rm backup
```

Para comprobarlo:

```bash
docker compose ps                                   # solo proxy muestra un puerto publicado
docker compose exec db getent hosts example.com     # sin salida; el código de salida es 2
```

## Dos réplicas detrás de un proxy

`web` se levanta con dos instancias (`deploy.replicas: 2` en `compose.yaml`) y nginx reparte las peticiones entre ellas. En `nginx/nginx.conf`, nginx consulta el DNS interno de Docker (`resolver 127.0.0.11 valid=5s`) y resuelve el nombre `web` en cada petición, así que no depende de las IPs de las réplicas. La otra alternativa que se probó (bloque `upstream` con `resolve`) está en `docs/alternativas/`; en las pruebas realizadas no se observó diferencia entre las dos.

**Cómo verlo:** el proxy agrega el header `X-Served-By` con la IP de la réplica que atendió la petición.

```bash
for i in $(seq 20); do curl -sI localhost:8080 | grep -i x-served-by; done | sort | uniq -c
```

Tienen que aparecer dos IPs distintas. Los resultados de las pruebas están en `docs/evidencias.md`.

**Límites:**

- **Sin verificación de salud por parte de nginx.** El `healthcheck` de Compose solo ordena el arranque (el proxy espera a que `web` esté sano). No retira del reparto a una réplica que falle después.
- **Caída de una réplica.** Al detener una réplica, en las pruebas realizadas (10 peticiones) no se observaron errores. No se probó con carga ni durante un tiempo más largo, así que no se puede asegurar que ninguna petición falle. nginx guarda en caché la respuesta DNS durante 5 segundos (`valid=5s`), por lo que en ese lapso podría seguir enviando peticiones a una réplica que ya no existe.
- **Sin sesiones compartidas.** Las réplicas no comparten memoria. Por eso la aplicación no guarda estado en la instancia: todo el estado vive en la base de datos, que es la misma para las dos.

## Seguridad básica

**Secretos**

- Las credenciales de la base están en `.env`, que **no se sube al repositorio** (está en `.gitignore`).
- `.env.example` sí se versiona, pero solo con valores ficticios: sirve para saber qué variables completar (`cp .env.example .env`) sin exponer datos reales.

**Privilegios**

- El contenedor `web` corre con un usuario sin privilegios (`app`, uid 1000), no como root. Se puede comprobar con `docker compose exec web id`.
- Ningún servicio usa `privileged` ni publica puertos de más.
- Cada servicio tiene solo lo que necesita:

| Servicio | Redes | Acceso a archivos |
|---|---|---|
| `proxy` | `frontend` | `nginx.conf` montado en solo lectura |
| `web` | `frontend`, `backend` | lee las variables de `.env` |
| `db` | `backend` | volumen `pgdata` |
| `backup` | `backend` | escribe en `./backups` |

**Riesgos abiertos**

| Riesgo | Mitigación posible | Por qué no se hizo |
|---|---|---|
| HTTP sin TLS: el tráfico viaja sin cifrar | Terminar TLS en el proxy con un certificado (propio o de una autoridad) | Fuera del alcance del TP; se usa en `localhost` y en una red local de prueba |
| El formulario no tiene autenticación | Agregar login en la app o autenticación básica en nginx | Fuera del alcance del TP |
| La contraseña de la DB está en texto plano en `.env` | Usar `secrets` de Compose o un gestor de secretos | Se prefirió mantener el flujo simple `cp .env.example .env` |
| Los dumps de `./backups` no están cifrados | Cifrarlos (por ejemplo con `gpg` o `age`) y guardarlos fuera del repositorio | Fuera del alcance del TP |

## Acceso local vs. remoto

- **En la misma PC:** `http://localhost:8080`.
- **Desde otra máquina de la red local:** `http://<IP de la PC>:8080`. La IP se obtiene con `ipconfig` (en Windows). Hay que permitir el puerto `8080` de entrada en el firewall de Windows; si no, la conexión desde otra máquina queda bloqueada.
- Si se cambia `APP_PORT` en `.env`, el puerto de esas direcciones cambia también.

En `compose.yaml` el puerto se publica como `8080:80`, y en `docker compose ps` aparece como `0.0.0.0:8080->80/tcp`. `0.0.0.0` significa "todas las interfaces de la PC": por eso otras máquinas de la red pueden llegar.

Para limitarlo a la propia PC, el puerto del proxy se publicaría así:

```yaml
    ports:
      - "127.0.0.1:${APP_PORT:-8080}:80"
```

Con eso, `http://localhost:8080` seguiría funcionando, pero ninguna otra máquina podría conectarse, aunque el firewall lo permita.

El acceso remoto hereda los riesgos abiertos de la sección anterior: HTTP sin cifrar y formulario sin autenticación.
