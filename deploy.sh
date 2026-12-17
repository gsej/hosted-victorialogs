#!/usr/bin/env bash
# Redeploy VictoriaLogs to the M900 Proxmox LXC.
#
# Re-runs the Ansible playbook, which updates the box's clone to origin/master,
# delivers .env, pulls the pinned image, restarts the container if anything
# changed, and waits for /health.
# Idempotent. The log data is on a separate mount and is not touched.
#
# Prerequisites:
# - The code must already be pushed to origin/master — the box deploys from its
#   own clone, not this checkout.
# - KeePassXC unlocked: the basic-auth password comes from its Secret Service,
#   and the SSH deploy key from its SSH agent. See "Secrets" in README.md.
set -euo pipefail

if ! VICTORIALOGS_HTTP_PASSWORD="$(secret-tool lookup Title hosted-victorialogs.logs.password)" || [[ -z "$VICTORIALOGS_HTTP_PASSWORD" ]]; then
  echo "Couldn't read hosted-victorialogs.logs.password from KeePassXC: is it unlocked, and is the entry in the homelab group?" >&2
  exit 1
fi
export VICTORIALOGS_HTTP_PASSWORD

cd "$(dirname "$0")/ansible"
ansible-playbook -i m900-inventory.ini site.yml
