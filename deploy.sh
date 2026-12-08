#!/usr/bin/env bash
# Redeploy VictoriaLogs to the M900 Proxmox LXC.
#
# Re-runs the Ansible playbook, which updates the box's clone to origin/master,
# delivers .env, pulls the pinned image, restarts the container if anything
# changed, and waits for /health.
# Idempotent. The log data is on a separate mount and is not touched.
#
# Prerequisite: the code must already be pushed to origin/master — the box
# deploys from its own clone, not this checkout.
set -euo pipefail

cd "$(dirname "$0")/ansible"
ansible-playbook -i m900-inventory.ini site.yml
