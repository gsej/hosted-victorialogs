# AGENTS.md

Guidance for working in this repo. Setup, secrets and deploy steps are in
`README.md`.

## What this is

IaC for a self-hosted VictoriaLogs on the M900 Proxmox box: LXC 111
`hosted-victorialogs-m900` at `192.168.1.251`, LAN only. It's the central log
store: first for `../hosted-caddy`'s access logs, then the router's syslog and the
apps' logs. The plan and its status are in `../security/ingress-logging.md`. Same
pattern as `../hosted-keycloak`'s `infra/` and `ansible/`.

## Rules

- **Never print secret files:** `ansible/secrets/.env`,
  `ansible/secrets/deploy_key`, `~/.config/homelab/secrets.env`, any Terraform
  state, or `.env` on the box.
- **Keep the image pinned** in `docker-compose.yml`; read the changelog before
  moving it.
- **Keep basic auth on.** An empty `httpAuth_username` turns auth off silently;
  the playbook's last check (UI returns 401) catches that.
- **Keep it LAN only:** don't add a hosted-caddy route for it, and never forward
  :9428 or UDP 514 at the router. UDP 514 (syslog from the router) has no login.
- **UDP 514 is the `vector` container**, not VictoriaLogs: it relays the router's
  syslog and sets `_msg` (`vector/vector.yaml`). Keep its image at the same
  version as `../hosted-caddy`'s Vector. Test changes with `vector test` or
  `vector validate` in that image before committing.
- **Keep the disk cap** (`-retention.maxDiskSpaceUsageBytes`) below the data
  volume's size.
- Applying Terraform or running the playbook needs the user's go-ahead each time,
  separate from approval to change the repo.

## Related repos

- `../security`: why this exists, and the plan (`ingress-logging.md`).
- `../hosted-caddy`: the first log source.
- `../proxmox`: host-level config and backups (`backup-full.sh`).
- `../ubiquiti-network`: `ip-allocation.md` (`.251`).
