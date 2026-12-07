#!/usr/bin/env bash
# Removes the lab nodes and their network.
set -euo pipefail
for name in lb1 app1 app2 app3 db1; do incus delete --force "$name" 2>/dev/null || true; done
incus network delete flasknet 2>/dev/null || true
