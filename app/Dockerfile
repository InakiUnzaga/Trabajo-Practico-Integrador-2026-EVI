# Imagen base fijada (reproducibilidad): Python 3.12 sobre Debian "slim"
# (más chica que la imagen completa; alpine da problemas con ruedas binarias).
FROM python:3.12.16-slim

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1

WORKDIR /app

# Primero las dependencias (se cachean si no cambia requirements.txt)
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# Después el código
COPY app.py .

# Usuario sin privilegios: la app no necesita root para escuchar en 8000
RUN useradd --create-home --uid 1000 app
USER app

EXPOSE 8000

# gunicorn: servidor WSGI de producción (el server de desarrollo de Flask no lo es)
CMD ["gunicorn", "--bind", "0.0.0.0:8000", "--workers", "2", "--access-logfile", "-", "app:app"]
