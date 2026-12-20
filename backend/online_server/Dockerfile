FROM python:3.12-slim

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PORT=8080 \
    BADMINTON_DATA_DIR=/app/data \
    BADMINTON_WEB_DIST=/app/dist/web

WORKDIR /app

COPY backend/online_server/requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

COPY backend/online_server/server.py .
COPY dist/web /app/dist/web

EXPOSE 8080

CMD ["sh", "-c", "uvicorn server:app --host 0.0.0.0 --port ${PORT:-8080} --ws-ping-interval 20 --ws-ping-timeout 20"]
