# Autoevaluación con la rúbrica

> Marcar un nivel y citar **una evidencia** por criterio. Niveles: En inicio, En proceso,
> Logrado, Destacado. Los niveles de V1 son una propuesta: revisarlos antes de entregar.
> En V2, anotar la devolución recibida y qué se cambió.

| Criterio | Nivel V1 | Evidencia V1 | Devolución recibida | Nivel V2 | Qué mejoramos en V2 |
|---|---|---|---|---|---|
| Despliegue reproducible | Logrado (Destacado si se completa la prueba de despliegue cruzado) | README, sección Despliegue. Versiones fijadas en Dockerfile, `requirements.txt` y `compose.yaml`. Evidencia 1 | | | |
| Persistencia y recuperación | Destacado | Evidencias 5 y 6: conserva con `down`/`up` y recupera tras `down -v`. El restore mide tiempo y filas. README explica qué se puede perder y una mejora | | | |
| Red y exposición | _[completa B]_ | _[completa B: diagrama, redes, puerto publicado]_ | | | |
| Seguridad básica | _[completa B]_ | _[completa B: .env.example, usuario no root (evidencia 4), riesgos y mitigaciones]_ | | | |
| Evidencias y bitácora | Logrado | `docs/evidencias.md` con esperado/observado/conclusión. `docs/bitacora.md` | | | |
| Uso documentado de la IA | Logrado | `docs/bitacora.md`: herramienta, consulta, respuesta, qué se aceptó o descartó y prueba propia | | | |
| Transferencia y defensa | _[completar tras el despliegue cruzado]_ | Cada integrante defiende su decisión de la bitácora | | | |

## Bonus

| Bonus | Estado | Evidencia |
|---|---|---|
| Botón de rescate | Hecho (A) | `scripts/backup.*` y `scripts/restore.*`. El restore se verifica solo (evidencia 6) |
| Dos réplicas, un servicio | Pendiente (B) | |
| Detective de incidentes | Opcional | Idea: poner una contraseña incorrecta en una copia de `.env` y diagnosticar con `docker compose logs web` |
