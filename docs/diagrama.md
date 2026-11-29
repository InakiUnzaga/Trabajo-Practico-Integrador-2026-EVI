# Diagrama de arquitectura

Refleja el `compose.yaml` actual del proyecto `libro-visitas`.

```mermaid
flowchart LR
  usuario["Navegador / curl<br/>(host)"]

  subgraph compose["Proyecto Compose: libro-visitas"]
    subgraph frontend["red frontend"]
      proxy["proxy<br/>nginx:1.28.0-alpine<br/>escucha en 80"]
    end

    web1["web-1<br/>libro-visitas/web:1.0<br/>8000/tcp, sin publicar<br/>redes: frontend + backend"]
    web2["web-2<br/>libro-visitas/web:1.0<br/>8000/tcp, sin publicar<br/>redes: frontend + backend"]

    subgraph backend["red backend (internal: true)"]
      db["db<br/>postgres:16.16<br/>sin puertos publicados"]
      backup["backup<br/>postgres:16.16<br/>solo con profile tools"]
    end

    pgdata[("volumen pgdata")]
  end

  carpeta[("./backups<br/>bind mount en el host")]

  usuario -->|"8080 a 80"| proxy
  proxy -->|"frontend: web:8000"| web1
  proxy -->|"frontend: web:8000"| web2
  web1 -->|"backend"| db
  web2 -->|"backend"| db
  backup -->|"backend: pg_dump"| db
  db --- pgdata
  backup --- carpeta
```

## Correspondencia con el `compose.yaml`

| Servicio | Imagen | Redes | Puerto publicado en el host | Almacenamiento |
|---|---|---|---|---|
| `proxy` | `nginx:1.28.0-alpine` | `frontend` | `8080` a `80` (`APP_PORT`, 8080 por defecto) | `./nginx/nginx.conf` (solo lectura) |
| `web` (2 réplicas) | `libro-visitas/web:1.0` | `frontend`, `backend` | ninguno (`8000/tcp` solo dentro de Docker) | — |
| `db` | `postgres:16.16` | `backend` | ninguno | volumen `pgdata` |
| `backup` (profile `tools`) | `postgres:16.16` | `backend` | ninguno | `./backups` (bind mount) |

## Qué puede ver cada servicio

- El `proxy` está solo en `frontend`: alcanza a `web`, pero no a `db`.
- `db` está solo en `backend`: la ven `web` y `backup`, y no la ve el `proxy`.
- `backend` es `internal: true`, así que `db` y `backup` no tienen salida a internet.
- El único punto de entrada desde el host es el puerto publicado por el `proxy`.
