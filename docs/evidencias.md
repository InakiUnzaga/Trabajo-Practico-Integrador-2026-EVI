# Evidencias — Integrante B (red, exposición, seguridad y entrega)

Cada fila: acción / esperado / observado / conclusión.
Las filas marcadas como _Pendiente_ se completan cuando se haga la prueba.

## Bloque 1. Red y exposición (dos redes + proxy)

| # | Acción | Esperado | Observado | Conclusión |
|---|---|---|---|---|
| 1 | `docker compose ps` con el stack levantado | Solo `proxy` publica un puerto; `db` y `web` no publican nada hacia el host | `proxy`: `0.0.0.0:8080->80/tcp`. `web`: `8000/tcp` (expuesto solo dentro de la red de Docker, sin publicar). `db`: sin puertos. `db` figura `healthy` | El único punto de entrada desde el host es el proxy en el puerto 8080. `web` y `db` quedan accesibles solo desde las redes internas |
| 2 | `docker compose exec db getent hosts example.com; echo $?` | La DB no resuelve nombres externos (red `backend` con `internal: true`) | Sin salida del `getent` y código de salida `2` | La DB no tiene salida a internet: la red `backend` es interna |
| 3 | `curl -I localhost:8080` | `200 OK` y header `X-Served-By` con la IP:puerto de la instancia que respondió | `HTTP/1.1 200 OK`, `Server: nginx/1.28.0`, `X-Served-By: 172.21.0.2:8000` (repetido en dos corridas, con una sola instancia de `web`) | El proxy atiende en el 8080 y reenvía a `web:8000`. Con una sola réplica, siempre responde la misma IP |
| 4 | Abrir `http://localhost:8080` en el navegador y cargar un mensaje | La página carga a través del proxy y el mensaje se guarda y se lista | _Pendiente_ | _Pendiente_ |
| 5 | `docker network inspect libro-visitas_backend --format '{{.Internal}}'` y `docker network inspect libro-visitas_frontend` | `backend` con `Internal: true`; en `frontend` solo `proxy` y `web`; `db` ausente de `frontend` | _Pendiente_ | _Pendiente_ |

## Bloque 2. Compatibilidad con la parte de A (backup)

| # | Acción | Esperado | Observado | Conclusión |
|---|---|---|---|---|
| 6 | `docker compose --profile tools run --rm backup` después de pasar a las dos redes | El backup sigue llegando a la DB por la red `backend` y crea el dump | `Backup creado: /backups/dump_20261128_191534.sql (2394 bytes)`; `Filas en 'mensajes' al momento del backup: 1` | Con la DB sin puertos publicados, el backup funciona porque el servicio `backup` está en la red `backend` |

## Bloque 3. Réplicas y balanceo (Paso 3)

### Opción 1: `resolver 127.0.0.11` + variable en `proxy_pass`

| # | Acción | Esperado | Observado | Conclusión |
|---|---|---|---|---|
| 7 | `cp nginx/nginx.opcion1.conf nginx/nginx.conf`, `docker compose up -d --build --wait`, `docker compose restart proxy` y `docker compose ps` | Dos instancias de `web` en estado `healthy`; solo el proxy publica puerto | `libro-visitas-web-1` y `libro-visitas-web-2` en `healthy` (puerto `8000/tcp` sin publicar); `proxy` con `0.0.0.0:8080->80/tcp` | `deploy.replicas: 2` crea las dos réplicas y el healthcheck contra `/health` las marca como sanas |
| 8 | 20 × `curl -sI localhost:8080` contando `X-Served-By` | Dos IPs distintas | 8 peticiones a `172.21.0.2:8000` y 12 a `172.21.0.3:8000` | El proxy reparte entre las dos réplicas, aunque no de forma pareja en esta corrida (una sola corrida, no se repitió) |
| 9 | `docker stop libro-visitas-web-1` y 10 × `curl -s -o /dev/null -m 10 -w "%{http_code} %{time_total}s\n"` | Ver si sigue respondiendo y si alguna petición falla o tarda | 10 de 10 con `200`, cada una en ~0,011 s | En esta prueba, con una réplica detenida no se observaron errores ni demoras. No se registró `X-Served-By`, así que no está confirmado qué instancia atendió cada petición |
| 10 | `docker compose up -d --force-recreate web` y 10 × `curl` con código HTTP | Ver si el proxy encuentra las réplicas recreadas | 10 de 10 con `200` (sin tiempos ni `X-Served-By`) | El proxy siguió respondiendo tras recrear `web`. No se verificó si las IPs cambiaron, por lo que esta prueba todavía no distingue entre resolver al arrancar y resolver por petición |

### Opción 2: bloque `upstream` con `server web:8000 resolve;`

| # | Acción | Esperado | Observado | Conclusión |
|---|---|---|---|---|
| 11 | `cp nginx/nginx.opcion2.conf nginx/nginx.conf`, `docker compose up -d --build --wait`, `docker compose restart proxy` y `docker compose ps` | Dos instancias de `web` en `healthy`; el proxy arranca con `zone` y `resolve` | `web-1` y `web-2` en `healthy`; `proxy` con `0.0.0.0:8080->80/tcp` y `Up` tras el reinicio | nginx 1.28.0 acepta `resolve` dentro del `upstream` (con `zone`) |
| 12 | 20 × `curl -sI localhost:8080` contando `X-Served-By` | Dos IPs distintas | 10 peticiones a `172.21.0.2:8000` y 10 a `172.21.0.3:8000` | Reparto parejo entre las dos réplicas en esta corrida |
| 13 | `docker stop libro-visitas-web-1` y 10 × `curl` con código y tiempo | Ver si sigue respondiendo y si alguna petición falla o tarda | 10 de 10 con `200`, cada una en ~0,011 s | Igual que la opción 1: no se observaron errores ni demoras. Tampoco se registró `X-Served-By` |
| 14 | `docker compose up -d --force-recreate web` y 10 × `curl` | Ver si el proxy encuentra las réplicas recreadas | _Pendiente_ | _Pendiente_ |

### Comparación y decisión

| # | Acción | Esperado | Observado | Conclusión |
|---|---|---|---|---|
| 15 | Agregar una tercera réplica (`--scale web=3`) con cada opción y contar `X-Served-By` | El proxy incorpora la nueva réplica sin reiniciarse | _Pendiente_ | _Pendiente_ |
| 16 | Repetir la prueba de caída registrando `X-Served-By` junto con el código y el tiempo | Confirmar qué réplica atiende cuando una está detenida | _Pendiente_ | _Pendiente_ |

**Opción elegida:** Opción 1 (resolver + variable en `proxy_pass`). Motivo: en las pruebas realizadas (reparto y réplica detenida) no se observó diferencia entre las dos opciones. Las filas 14 a 16 quedan pendientes.

## Bloque 4. Despliegue cruzado (Paso 6)

_Pendiente._

## Bloque 5. Seguridad básica

| # | Acción | Esperado | Observado | Conclusión |
|---|---|---|---|---|
| 17 | `docker compose exec web id` | El proceso de la app corre con un usuario sin privilegios | `uid=1000(app) gid=1000(app) groups=1000(app)` | `web` no corre como root, como indica la sección Seguridad básica del README |
