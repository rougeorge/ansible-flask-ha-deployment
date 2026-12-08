FROM python:3.12-slim

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    FLASK_APP=app.py \
    LISTENING_HOST=0.0.0.0 \
    LISTENING_PORT=5000

RUN apt-get update && apt-get install -y --no-install-recommends \
    curl \
    && rm -rf /var/lib/apt/lists/*

RUN groupadd -r flaskgroup \
    && useradd -r -g flaskgroup -d /opt/flask -s /usr/sbin/nologin flaskuser \
    && mkdir -p /opt/flask/log \
    && chown -R flaskuser:flaskgroup /opt/flask

WORKDIR /opt/flask

COPY ansible/roles/flask/files/requirements.txt /opt/flask/requirements.txt
RUN pip install --no-cache-dir --upgrade pip \
    && pip install --no-cache-dir -r /opt/flask/requirements.txt gunicorn

COPY --chown=flaskuser:flaskgroup flask/ /opt/flask/
COPY --chown=flaskuser:flaskgroup swarm/entrypoint.sh /opt/flask/entrypoint.sh
RUN chmod 0755 /opt/flask/entrypoint.sh

USER flaskuser
EXPOSE 5000

ENTRYPOINT ["/opt/flask/entrypoint.sh"]
