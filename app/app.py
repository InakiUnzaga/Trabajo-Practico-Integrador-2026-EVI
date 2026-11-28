"""Libro de visitas: app web mínima en Flask que guarda mensajes en PostgreSQL.

Toda la información vive en la base de datos (no hay estado en memoria dentro del
contenedor), así que recrear o escalar el servicio web no pierde datos.
"""
import os
import socket
import time

import psycopg
from flask import Flask, jsonify, redirect, render_template_string, request

HOST = socket.gethostname()  # nombre del contenedor: sirve para ver qué réplica respondió

DB_URL = (
    f"postgresql://{os.environ['POSTGRES_USER']}:{os.environ['POSTGRES_PASSWORD']}"
    f"@{os.environ.get('POSTGRES_HOST', 'db')}:5432/{os.environ['POSTGRES_DB']}"
)

app = Flask(__name__)

PAGINA = """<!doctype html>
<html lang="es">
<head>
<meta charset="utf-8">
<title>Libro de visitas</title>
<style>
  body { font-family: system-ui, sans-serif; max-width: 640px; margin: 2rem auto; padding: 0 1rem; }
  form { display: grid; gap: .5rem; margin-bottom: 1.5rem; }
  input, textarea, button { font: inherit; padding: .5rem; }
  li { border-bottom: 1px solid #ddd; padding: .5rem 0; }
  small { color: #666; }
</style>
</head>
<body>
<h1>Libro de visitas</h1>
<form method="post" action="/mensaje">
  <input name="autor" placeholder="Tu nombre" maxlength="60" required>
  <textarea name="texto" placeholder="Dejá un mensaje" maxlength="500" rows="3" required></textarea>
  <button>Guardar</button>
</form>
<p>{{ mensajes|length }} mensaje(s) guardados en PostgreSQL</p>
<ul>
{% for m in mensajes %}
  <li><strong>{{ m[1] }}</strong>: {{ m[2] }}<br><small>{{ m[3].strftime('%d/%m/%Y %H:%M') }}</small></li>
{% endfor %}
</ul>
<hr>
<small>Respondió la réplica: <code>{{ host }}</code></small>
</body>
</html>"""


def conectar():
    return psycopg.connect(DB_URL)


def init_db(intentos=15, espera=2):
    """Crea la tabla si no existe. Reintenta porque la DB puede tardar en arrancar."""
    for i in range(1, intentos + 1):
        try:
            with conectar() as con:
                con.execute(
                    """CREATE TABLE IF NOT EXISTS mensajes (
                        id        SERIAL PRIMARY KEY,
                        autor     TEXT NOT NULL,
                        texto     TEXT NOT NULL,
                        creado_en TIMESTAMPTZ NOT NULL DEFAULT now()
                    )"""
                )
            print(f"[{HOST}] Base de datos lista", flush=True)
            return
        except psycopg.OperationalError as e:
            print(f"[{HOST}] DB no disponible ({i}/{intentos}): {e}", flush=True)
            time.sleep(espera)
    raise SystemExit("No se pudo conectar a la base de datos")


@app.get("/")
def index():
    with conectar() as con:
        mensajes = con.execute(
            "SELECT id, autor, texto, creado_en FROM mensajes ORDER BY creado_en DESC"
        ).fetchall()
    return render_template_string(PAGINA, mensajes=mensajes, host=HOST)


@app.post("/mensaje")
def crear_mensaje():
    autor = request.form.get("autor", "").strip()[:60]
    texto = request.form.get("texto", "").strip()[:500]
    if autor and texto:
        with conectar() as con:
            con.execute("INSERT INTO mensajes (autor, texto) VALUES (%s, %s)", (autor, texto))
    return redirect("/")


@app.get("/health")
def health():
    """Lo usa el healthcheck de Compose: verifica que la DB responde."""
    try:
        with conectar() as con:
            con.execute("SELECT 1")
        return jsonify(status="ok", host=HOST)
    except psycopg.OperationalError as e:
        return jsonify(status="error", host=HOST, detail=str(e)), 503


init_db()
