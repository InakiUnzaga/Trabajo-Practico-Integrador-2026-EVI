# Evidencias — Integrante B (red, exposición, seguridad y entrega)

Cada fila: acción / esperado / observado / conclusión.
Las filas marcadas como _Pendiente_ se completan cuando se haga la prueba.

## Bloque 1. Red y exposición (dos redes + proxy)

| # | Acción | Esperado | Observado | Conclusión |
|---|---|---|---|---|
| 1 | `docker compose ps` con el stack levantado | Solo `proxy` publica un puerto; `db` y `web` no publican nada hacia el host | `proxy`: `0.0.0.0:8080->80/tcp`. `web`: `8000/tcp` (expuesto solo dentro de la red de Docker, sin publicar). `db`: sin puertos. `db` figura `healthy` | El único punto de entrada desde el host es el proxy en el puerto 8080. `web` y `db` quedan accesibles solo desde las redes internas |
| 2 | `docker compose exec db getent hosts example.com; echo $?` | La DB no resuelve nombres externos (red `backend` con `internal: true`) | Sin salida del `getent` y código de salida `2` | La DB no tiene salida a internet: la red `backend` es interna |
| 3 | `curl -I localhost:8080` | `200 OK` y header `X-Served-By` con la IP:puerto de la instancia que respondió | `HTTP/1.1 200 OK`, `Server: nginx/1.28.0`, `X-Served-By: 172.21.0.2:8000` (repetido en dos corridas, con una sola instancia de `web`) | El proxy atiende en el 8080 y reenvía a `web:8000`. Con una sola réplica, siempre responde la misma IP |
| 4 | Abrir `http://localhost:8080` en el navegador y cargar un mensaje | La página carga a través del proxy y el mensaje se guarda y se lista | La página "Libro de visitas" carga y muestra "3 mensaje(s) guardados en PostgreSQL". El último es del 29/11/2026 18:36 y los anteriores (28/11/2026 22:05 y 22:21) siguen listados. Al pie indica la réplica que respondió: `edfc5a6ecc2f`. Con `curl -s localhost:8080 \| grep -i confession` el HTML devuelve `<li><strong>dave</strong>: i&#39;ve got another confession to make<br><small>29/11/2026 18:36</small></li>` | El mensaje se guarda en la base y se lista a través del proxy. La propia aplicación informa qué réplica atendió la petición. El apóstrofe llega escapado (`&#39;`), por eso el `grep` con la frase completa no coincidía |
| 5 | `docker network inspect libro-visitas_backend --format '{{.Internal}}'`, y `docker network inspect <red> --format '{{range .Containers}}{{.Name}} {{end}}'` para `libro-visitas_frontend` y `libro-visitas_backend` | `backend` con `Internal: true`; en `frontend` solo `proxy` y `web`, sin `db`; en `backend` solo `db` y `web`, sin `proxy` | `backend` interna: `true`. `frontend`: `libro-visitas-web-2`, `libro-visitas-proxy-1`, `libro-visitas-web-1`. `backend`: `libro-visitas-web-2`, `libro-visitas-db-1`, `libro-visitas-web-1` | La red `backend` es interna. El proxy comparte red solo con `web` y no con `db`; la `db` comparte red solo con `web`. Coincide con el diagrama |

## Bloque 2. Compatibilidad con la parte de A (backup)

| # | Acción | Esperado | Observado | Conclusión |
|---|---|---|---|---|
| 6 | `docker compose --profile tools run --rm backup` después de pasar a las dos redes | El backup sigue llegando a la DB por la red `backend` y crea el dump | `Backup creado: /backups/dump_20261128_191534.sql (2394 bytes)`; `Filas en 'mensajes' al momento del backup: 1` | Con la DB sin puertos publicados, el backup funciona porque el servicio `backup` está en la red `backend` |

## Bloque 3. Réplicas y balanceo (Paso 3)

Configuración usada: `resolver 127.0.0.11 valid=5s` y una variable en `proxy_pass` (`nginx/nginx.conf`).

Las IPs de las réplicas cambiaron entre pruebas por los reinicios (primero `172.21.0.2` y `172.21.0.3`; después `172.21.0.3` y `172.21.0.4`). Cada fila muestra las que estaban vigentes en ese momento.

| # | Acción | Esperado | Observado | Conclusión |
|---|---|---|---|---|
| 7 | `docker compose up -d --build --wait`, `docker compose restart proxy` y `docker compose ps` | Dos instancias de `web` en estado `healthy`; solo el proxy publica puerto | `libro-visitas-web-1` y `libro-visitas-web-2` en `healthy` (puerto `8000/tcp` sin publicar); `proxy` con `0.0.0.0:8080->80/tcp` | `deploy.replicas: 2` crea las dos réplicas y el healthcheck contra `/health` las marca como sanas |
| 8 | 20 × `curl -sI localhost:8080` contando `X-Served-By` | Dos IPs distintas | 8 peticiones a `172.21.0.2:8000` y 12 a `172.21.0.3:8000` | El proxy reparte entre las dos réplicas, aunque no de forma pareja en esta corrida (una sola corrida, no se repitió) |
| 9 | `docker stop libro-visitas-web-1` y 10 × `curl -s -o /dev/null -m 10 -w "%{http_code} %{time_total}s\n"` | Ver si sigue respondiendo y si alguna petición falla o tarda | 10 de 10 con `200`, cada una en ~0,011 s | Con una réplica detenida no se observaron errores ni demoras en esta prueba. No se registró `X-Served-By`, así que no está confirmado qué instancia atendió cada petición |
| 10 | `docker compose up -d --force-recreate web` y 10 × `curl` con código HTTP | Ver si el proxy encuentra las réplicas recreadas | 10 de 10 con `200` (sin tiempos ni `X-Served-By`) | El proxy siguió respondiendo tras recrear `web`. No se verificó si las IPs cambiaron (ver fila 13) |
| 11 | `docker stop libro-visitas-web-1` y 30 × `curl` (uno cada 0,5 s) registrando `X-Served-By`, código y tiempo | Confirmar qué réplica atiende cuando una está detenida | Con `web-1` (`172.21.0.4`) detenida, las 30 peticiones respondieron `200` desde `172.21.0.3:8000` (`web-2`), entre 10,3 y 14,1 ms. Ninguna fue a la réplica detenida | Con una réplica detenida, todo el tráfico fue a la réplica viva, sin errores ni demoras. Esta prueba no tuvo tráfico durante la caída, así que no evalúa la ventana de caché DNS (`valid=5s`); eso se prueba en la fila 12 |
| 12 | Réplica caída con tráfico continuo: 40 × `curl` (uno cada ~0,25 s, `-m 10`), deteniendo `web-1` hacia el segundo 3 | Ver qué pasa con las peticiones justo durante la caída | Las primeras 12 peticiones se repartieron entre `172.21.0.3` (6) y `172.21.0.4` (6), todas con `200`. Al detener `web-1`, una petición terminó con código `000` tras 10,01 s (cortada por `-m 10`, sin respuesta ni `X-Served-By`). Las 27 siguientes fueron todas a `172.21.0.3` con `200`, entre 10,3 y 14,2 ms | En el momento de la caída se perdió 1 de 40 peticiones (quedó colgada hasta el límite del cliente); después el proxy dejó de usar la réplica detenida sin más errores. Falta saber si fue una petición en curso o una enviada a la IP caída (revisar logs del proxy) |
| 13 | `docker inspect` de las IPs, `docker compose up -d --force-recreate --wait web`, `docker inspect` de nuevo y 20 × `curl` contando `X-Served-By` | Ver si las IPs cambian y si el proxy sigue repartiendo entre las réplicas nuevas | _Pendiente_ | _Pendiente_ |
| 14 | `docker compose up -d --scale web=3 --no-recreate --wait` y 30 × `curl` contando `X-Served-By` | El proxy incorpora la tercera réplica sin reiniciarse | _Pendiente_ | _Pendiente_ |

**Decisión:** se mantiene esta configuración (resolver + variable en `proxy_pass`). Motivo: en las pruebas realizadas no se notó diferencia con la otra alternativa. Esa alternativa (bloque `upstream` con `resolve`) se probó solo con el reparto (10 y 10 peticiones a cada IP, frente a 8 y 12 de esta configuración, una corrida cada una) y con una réplica detenida (10 de 10 con `200`, igual que acá). Se descartó y no se siguió comparando.

## Bloque 4. Despliegue cruzado (Paso 6)

_Pendiente._

## Bloque 5. Seguridad básica

| # | Acción | Esperado | Observado | Conclusión |
|---|---|---|---|---|
| 15 | `docker compose exec web id` | El proceso de la app corre con un usuario sin privilegios | `uid=1000(app) gid=1000(app) groups=1000(app)` | `web` no corre como root, como indica la sección Seguridad básica del README |
