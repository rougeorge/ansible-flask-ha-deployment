#!/bin/sh
set -eu

mkdir -p /opt/flask/log
LOG_FILE="/opt/flask/log/application.log"
REGISTER_URL="${REGISTER_URL:-http://lb/add_user}"

gunicorn --bind "${LISTENING_HOST:-0.0.0.0}:${LISTENING_PORT:-5000}" \
  --workers 2 \
  --access-logfile "$LOG_FILE" \
  --error-logfile "$LOG_FILE" \
  app:app >> "$LOG_FILE" 2>&1 &
APP_PID=$!

# Wait until local Flask/Gunicorn is listening
i=0
until curl -sf "http://127.0.0.1:${LISTENING_PORT:-5000}/" >/dev/null 2>&1; do
  i=$((i + 1))
  if [ "$i" -ge 30 ]; then
    echo "$(date -Iseconds) Flask failed to start in time" >> "$LOG_FILE"
    exit 1
  fi
  sleep 1
done

# Register this container's user & hostname via /add_user (GET)
attempt=0
until curl -sf "${REGISTER_URL}" >/dev/null 2>&1; do
  attempt=$((attempt + 1))
  if [ "$attempt" -ge 30 ]; then
    echo "$(date -Iseconds) Warning: /add_user registration failed via ${REGISTER_URL}" >> "$LOG_FILE"
    break
  fi
  sleep 2
done

wait "$APP_PID"
