# Bitácora de uso de IA

> Máximo una carilla. Una decisión por integrante. Completar los campos entre corchetes con
> datos propios: la **prueba propia** la tiene que correr cada uno y anotar lo que vio.

## Decisión 1 — Volumen nombrado y verificación de la recuperación

- **Autoría:** _[Nombre A]_
- **Herramienta:** Claude Code (modelo Claude), 28/11/2026.
- **Consulta:** "¿Conviene un volumen nombrado o un bind mount para los datos de PostgreSQL, y cómo demuestro que puedo recuperar los datos y no solo conservarlos?"
- **Respuesta relevante:** volumen nombrado para `pgdata` (Docker maneja los permisos del usuario
  `postgres` y en Windows evita problemas del sistema de archivos compartido) y bind mount solo para
  `./backups/`, así los dumps quedan en el host. Para distinguir conservar de recuperar: probar
  `down`/`up` por un lado y `down -v` seguido de restore por el otro, comparando filas.
- **Qué aceptamos / descartamos y por qué:** aceptamos el volumen nombrado y el conteo de filas
  esperado/observado. La primera versión de `restore.sh` copiaba el dump a `/tmp` del contenedor y
  fallaba en Git Bash por la conversión automática de rutas. Descartamos esa forma y pasamos el dump
  por stdin.
- **Prueba propia:** `./scripts/backup.sh`, `docker compose down -v`, `docker compose up -d --wait`, `./scripts/restore.sh`
  - Esperado: 0 mensajes después de `down -v`; después del restore, las mismas filas que en el backup.
  - Observado: _[completar]_
  - Conclusión: _[completar]_

## Decisión 2 — _[título: la decisión de B, por ejemplo cómo balancear dos réplicas detrás del proxy]_

- **Autoría:** _[Nombre B]_
- **Herramienta:** _[herramienta y fecha]_
- **Consulta:** _[la pregunta textual que le hiciste]_
- **Respuesta relevante:** _[resumen de lo que respondió]_
- **Qué aceptamos / descartamos y por qué:** _[completar, apoyado en la prueba]_
- **Prueba propia:** _[comando]_
  - Esperado: _[completar]_
  - Observado: _[completar]_
  - Conclusión: _[completar]_

---
_Fuentes consultadas además de la IA:_ documentación oficial de Docker Compose (`volumes`,
`profiles`, `healthcheck`) y de la imagen oficial de `postgres` en Docker Hub (`pg_dump`, `psql`).
