# Ansible Flask HA Deployment

High-availability deployment of a Flask application backed by MariaDB and Redis, with Ansible automation, Docker Swarm orchestration, and Nginx load balancing on port `80`.

## Architecture & Components

* **Application (`flask/`):** Flask web app (`app.py`), environment-driven configuration (`config.py`), and database initialization script (`initdb.py`) serving `/`, `/add_user`, and `/users`.
* **Docker Swarm (`swarm/`):** Container build (`Dockerfile`), startup script (`entrypoint.sh`), Nginx reverse proxy (`nginx.conf`), and stack definition (`docker-stack.yml`) running web replicas, MariaDB, Redis, and load balancer.
* **Ansible Automation (`ansible/`):** Playbook (`site.yml`), inventory (`inventory/hosts.yml`), variables (`group_vars/all.yml`), and roles (`database`, `flask`, `nginx`).
* **Docs & Scripts (`docs/`, `scripts/`):** Architecture diagram (`docs/architecture.svg`), notes (`docs/QUESTIONS.md`), and local VM/container helper scripts (`scripts/incus-up.sh`, `scripts/incus-down.sh`).

## Quick Start (Docker Swarm)

1. Initialize Swarm and deploy the stack:
   ```bash
   cd ~/Downloads/George_Routsi/devops-assignment/swarm
   docker swarm init
   docker stack deploy -c docker-stack.yml myapp
   ```

2. Initialize the database using `initdb.py`:
   ```bash
   docker run --rm --network myapp_appnet \
     --entrypoint python \
     -e MYSQL_DB_USER=flaskuser \
     -e DB_PASSWORD=flaskpassword \
     -e DB_HOST=db \
     -e DB_NAME=myapp \
     flask-app:swarm /opt/flask/initdb.py
   ```

3. Verify endpoints through Nginx on port `80`:
   ```bash
   curl -i -4 --max-time 5 -H "Host: devops.myapp.com" http://127.0.0.1/add_user
   curl -s -4 --max-time 5 -H "Host: devops.myapp.com" http://127.0.0.1/users
   echo ""
   curl -s -4 --max-time 5 -H "Host: devops.myapp.com" http://127.0.0.1/
   echo ""
   ```

## Tear Down Swarm

```bash
docker stack rm myapp
docker swarm leave --force
```
