#!/usr/bin/env bash
# Creates the lab nodes as Incus system containers on 192.168.33.0/24 and
# prepares them like fresh VMs (SSH, python3, an "ansible" sudo user).
set -euo pipefail
cd "$(dirname "$0")/.."

IMAGE=${IMAGE:-images:ubuntu/24.04}
NET=flasknet
declare -A NODES=([lb1]=192.168.33.10 [app1]=192.168.33.11 [app2]=192.168.33.12 [app3]=192.168.33.13 [db1]=192.168.33.20)

mkdir -p .ssh && chmod 700 .ssh
[[ -f .ssh/id_ed25519 ]] || ssh-keygen -q -t ed25519 -N '' -C ansible -f .ssh/id_ed25519
PUBKEY=$(cat .ssh/id_ed25519.pub)

incus network show "$NET" >/dev/null 2>&1 ||
  incus network create "$NET" ipv4.address=192.168.33.1/24 ipv4.nat=true ipv6.address=none

for name in lb1 app1 app2 app3 db1; do
  ip=${NODES[$name]}
  if ! incus info "$name" >/dev/null 2>&1; then
    incus init "$IMAGE" "$name" --network "$NET"
    incus config device set "$name" eth0 ipv4.address="$ip" 2>/dev/null ||
      incus config device override "$name" eth0 ipv4.address="$ip"
  fi
  incus start "$name" 2>/dev/null || true
done

for name in "${!NODES[@]}"; do
  echo "Preparing $name"
  for _ in $(seq 1 30); do incus exec "$name" -- true 2>/dev/null && break; sleep 1; done
  incus exec "$name" --env PUBKEY="$PUBKEY" -- bash -s <<'INNER'
set -e
for _ in $(seq 1 30); do apt-get update -qq && break; sleep 2; done
DEBIAN_FRONTEND=noninteractive apt-get install -y -qq openssh-server python3 sudo
id ansible >/dev/null 2>&1 || useradd -m -s /bin/bash ansible
echo 'ansible ALL=(ALL) NOPASSWD:ALL' > /etc/sudoers.d/ansible
install -d -m 700 -o ansible -g ansible /home/ansible/.ssh
echo "$PUBKEY" > /home/ansible/.ssh/authorized_keys
chown ansible:ansible /home/ansible/.ssh/authorized_keys
chmod 600 /home/ansible/.ssh/authorized_keys
INNER
done

echo
echo "Nodes are ready. Next:"
echo "  echo '192.168.33.10 devops.myapp.com' | sudo tee -a /etc/hosts"
echo "  cd ansible && ansible-playbook site.yml"
