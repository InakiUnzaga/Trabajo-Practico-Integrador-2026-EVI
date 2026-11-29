# Bitácora — Integrante B

## Decisión: cómo balancear las dos réplicas de `web` con nginx

**Autoría:** Alfredo
**Herramienta:** Claude (Anthropic), chat web
**Fecha:** 28 y 29 de noviembre de 2026

### Consulta

Adjunté el plan de trabajo del TP y escribí:

> tengo un repositorio con el que voy a trabajar con un compañero, ya está en github
> consulto por el balanceo de réplicas con nginx

### Respuesta relevante (resumida)

Claude propuso dos formas de que nginx encuentre las réplicas por el DNS interno de Docker, y me indicó probarlas en lugar de darlas por buenas:

1. **Opción 1:** `resolver 127.0.0.11 valid=5s;` y una variable en `proxy_pass` (`set $upstream http://web:8000;`), para que nginx resuelva `web` en cada petición y no una sola vez al arrancar.
2. **Opción 2:** un bloque `upstream` con `server web:8000 resolve;`, que además necesita `zone` y nginx 1.27.3 o posterior (se usó 1.28.0).

También me propuso pruebas para ver cómo reparte, qué pasa con una réplica detenida y qué pasa al recrear `web`.

### Qué acepté y qué descarté

- **Acepté la opción 1** (`nginx/nginx.conf`).
- **Descarté la opción 2.** La probé solo con el reparto y con una réplica detenida, sin tráfico durante la caída, y no noté diferencia, así que me quedé con la primera y no seguí comparando.

### Prueba propia (opción 1)

| Comando | Esperado | Observado | Conclusión |
|---|---|---|---|
| 20 × `curl -sI localhost:8080` contando `X-Served-By` | Dos IPs distintas | 8 y 12 peticiones a cada IP | Reparte entre las dos réplicas, no parejo en esta corrida |
| `docker stop libro-visitas-web-1` y 30 × `curl` registrando `X-Served-By`, código y tiempo | Ver qué réplica atiende y si algo falla | 30 de 30 con `200` desde la réplica viva, ~0,011 s | Sin errores ni demoras, pero sin tráfico durante la caída |
| 40 × `curl` continuos (uno cada ~0,25 s) deteniendo `web-1` en el segundo 3 | Ver qué pasa con las peticiones durante la caída | 1 petición terminó con código `000` tras 10 s (límite del cliente); las 27 siguientes fueron todas a la réplica viva con `200` | Se perdió 1 de 40 peticiones en el momento de la caída; después el proxy dejó de usar la réplica detenida |

### Contraste con mis pruebas: qué salió distinto o quedó pendiente

- **Predicción parcialmente confirmada.** Claude advirtió que, con una réplica detenida, podían aparecer peticiones lentas o fallidas. Las pruebas sin tráfico durante la caída no lo mostraron (10 de 10 y 30 de 30 con `200`), pero con tráfico continuo sí se perdió 1 de 40 peticiones. La decisión de quedarme con la opción 1 acepta ese límite: una petición en curso o enviada justo a la réplica caída puede fallar.
- **Causa sin confirmar.** No sé si la petición perdida fue una en curso en `web-1` o una enviada a la IP de la réplica caída. Falta revisar los logs del proxy.
- **Una sola corrida.** La pérdida de 1 de 40 se vio una vez; no sé si se repite siempre o fue una carrera de ese momento.
- **Pendientes.** Quedan sin hacer recrear `web` comparando las IPs antes y después, y agregar una tercera réplica (`docs/evidencias.md`, filas 13 y 14).
- **Errores de la IA en el proceso.** Ante un error con rutas de Windows, Claude asumió PowerShell y me dio `Copy-Item`, pero yo estaba en Git Bash. Además recomendó `git commit --amend` suponiendo que el commit no estaba subido; ya estaba en GitHub y hizo falta `git push --force-with-lease`.
