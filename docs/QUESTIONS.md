# Written questions

## 1. The production API is unreachable. What do you do?

1. **Acknowledge and size it up.** Say I'm on it, then find out who and what is
   affected: everyone or some users, since when, and whether anything was
   deployed or changed just before.
2. **Reproduce from outside and inside.** `curl -v` the public URL, check DNS
   and TLS, then the load balancer, then a single app node directly. The layer
   where the answer changes is where the fault is.
3. **Check the usual suspects in order.**
   - Load balancer: process up, listening on 80/443, upstreams marked healthy.
   - App nodes: `systemctl status`, `journalctl -u`, the application log, disk
     full, out of memory, port in use.
   - Dependencies: database and cache reachable, connection limits, disk space.
   - Network: security groups or firewall changes, DNS, expired certificates.
4. **Mitigate before fixing.** If a recent change is the likely cause, roll it
   back. If one node is bad, take it out of rotation. If a dependency is
   down, restore it or fail over. The goal is service back first.
5. **Communicate.** Post updates at a regular pace to the team and affected
   users, even when the update is "still investigating".
6. **Confirm recovery** with health checks and real requests, and watch
   metrics for a while.
7. **Afterwards**: a blameless post-mortem with timeline, root cause and
   follow-ups (monitoring that should have alerted first, a test, a runbook).

## 2. A bug came from a library version that differed from development. How do we prevent it?

Make the environment the same everywhere and make it impossible to drift:

- **Pin every dependency** (direct and transitive) with a lock file or
  hashes, for example `pip-compile` / `uv lock` / Poetry. Commit it.
- **Build once, promote the same artifact.** Build a container image (or a
  versioned package) in CI and deploy exactly that to staging and production,
  so production never installs anything on its own.
- **Develop in the same environment**: run the same image locally
  (Docker, devcontainers), with the same OS and Python version.
- **CI runs the tests inside that image**, and a staging environment that
  mirrors production receives the artifact before production does.
- **Keep it current on purpose**: automated updates (Dependabot or Renovate)
  open pull requests that go through the same tests, so versions move
  deliberately rather than by accident.
- **Provision with code** (Ansible, Terraform) so system packages are
  pinned and reviewed like application code.
