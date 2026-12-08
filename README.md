# Flask application deployment with Ansible

Deploys the Flask app on five Ubuntu 24.04 nodes: one Nginx load balancer,
three application servers and one database server. Everything is installed and
configured by Ansible. Also includes a Docker Swarm stack definition in `swarm/`
for running the services as containers on a Swarm cluster/node.

![architecture](docs/architecture.svg)

| Node | IP            | Role                                   |
|------|---------------|----------------------------------------|
| lb1  | 192.168.33.10 | Nginx on port 80, round-robin          |
| app1 | 192.168.33.11 | Gunicorn + Flask, `/opt/flask`         |
| app2 | 192.168.33.12 | Gunicorn + Flask, `/opt/flask`         |
| app3 | 192.168.33.13 | Gunicorn + Flask, `/opt/flask`         |
| db1  | 192.168.33.20 | MySQL (database `myapp`) and Redis     |

Only the load balancer answers on port 80, at `http://192.168.33.10` and
`http://devops.myapp.com`.

## Requirements

- A control machine with Ansible (ansible-core 2.15 or later) and the
  `community.mysql` collection. The Ubuntu `ansible` package includes it;
  otherwise run `ansible-galaxy collection install community.mysql`.
- Five Ubuntu 24.04 (or Debian 12) machines with the IPs above, SSH access and
  passwordless sudo for one user. Edit `ansible/inventory/hosts.yml` for your
  own machines (`ansible_host`, `ansible_user`, key).

### Lab setup used for development (Incus containers)

My lab VM cannot run nested hypervisors, so the nodes are Incus system
containers instead of hypervisor VMs. They have their own systemd, SSH, IP and
users, so Ansible treats them like VMs. The playbook does not depend on this.

    sudo apt install -y incus ansible
    sudo adduser $USER incus-admin && newgrp incus-admin
    incus admin init --minimal
    ./scripts/incus-up.sh          # creates the 5 nodes and the 192.168.33.0/24 network

## Deploy

    echo '192.168.33.10 devops.myapp.com' | sudo tee -a /etc/hosts
    cd ansible
    ansible-playbook site.yml

The last play checks that six requests are spread over all three app servers
and prints the registered users. Then try:

    curl http://devops.myapp.com/          # hostname changes on each request
    curl http://devops.myapp.com/users

The playbook is idempotent: run it again at any time. Remove the lab with
`./scripts/incus-down.sh`.

## Docker Swarm deployment (`swarm/`)

To deploy the stack via Docker Swarm using `swarm/docker-stack.yml`:

    cd swarm
    docker swarm init
    docker stack deploy -c docker-stack.yml myapp

Initialize the database with `initdb.py` on the `myapp_appnet` overlay network:

    docker run --rm --network myapp_appnet \
      --entrypoint python \
      -e MYSQL_DB_USER=flaskuser \
      -e DB_PASSWORD=flaskpassword \
      -e DB_HOST=db \
      -e DB_NAME=myapp \
      flask-app:swarm /opt/flask/initdb.py

Test the endpoints and tear down Swarm when finished:

    curl -i -4 --max-time 5 -H "Host: devops.myapp.com" http://127.0.0.1/add_user
    curl -s -4 --max-time 5 -H "Host: devops.myapp.com" http://127.0.0.1/users
    curl -s -4 --max-time 5 -H "Host: devops.myapp.com" http://127.0.0.1/
    docker stack rm myapp
    docker swarm leave --force

## How it meets the requirements

| Requirement | Implementation |
|---|---|
| App under `/opt/flask` | `flask_home` in `group_vars/all.yml` |
| Database initialised with `initdb.py` | Run once by the `flask` role against the `db` node |
| Three instances, one per VM | `app` group with app1 to app3 |
| Each machine registers itself on boot | `flask-register.service` calls its own `/add_user` after `flask.service` starts, with retries |
| One endpoint on port 80, round-robin | Nginx `upstream` (round-robin is its default) |
| Libraries and packages found from the code | `roles/flask/files/requirements.txt`, apt packages in the roles |
| App code unchanged | `flask/` is copied as is |
| Override `config.py` options | `config.py` reads environment variables; set them in `flask_env_extra` (see below) |
| Non-privileged user | `flask-<node>` system user with no login shell; hardened systemd unit |
| Logs in `/opt/flask/log/application.log` | Gunicorn access and error logs, plus captured stdout/stderr, rotated by logrotate |

### Overriding configuration

`ansible/group_vars/all.yml` builds the environment file `/etc/flask/flask.env`.
Add or change options without touching the code, for example:

    ansible-playbook site.yml -e '{"flask_env_extra": {"LISTENING_PORT": "8000"}}'

If you change the port, also set `flask_port` so Nginx follows it.

## Design decisions

- **Separate tiers** so each can be changed or scaled alone. To add an app
  server, add a host under `app:` in the inventory and rerun the playbook.
- **Secrets** are generated randomly on the first run and stored in `.secrets/`
  (git-ignored), never committed. The database user has only
  `SELECT, INSERT, CREATE` on `myapp` and can only connect from the app nodes.
- **One user per node.** `/add_user` stores the OS user name, which is unique, so
  nodes that shared a user would collide. Each node therefore runs as
  `flask-app1`, `flask-app2`, `flask-app3`.
- **Pinned dependencies.** The app uses older APIs (marshmallow 2,
  SQLAlchemy 1.x), so exact versions are pinned in a virtualenv.
- **Services bind to private addresses** only; MySQL and Redis accept
  connections from the private network.

## Known limitations

- `lb1` and `db1` are single points of failure.
- No TLS and no host firewall (containers share the lab's private bridge).
- Redis has no password because `app.py` cannot send one.
- `/add_user` and `/users` have no authentication, and `/add_user` writes on a GET.
- Changing the generated database password later does not update an existing
  MySQL user.
