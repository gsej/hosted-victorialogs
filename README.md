# hosted-victorialogs

A self-hosted [VictoriaLogs](https://docs.victoriametrics.com/victorialogs/) log
store for the homelab, with a web UI for searching the logs. It's here first to
show what comes in through the internet-facing Caddy (`hosted-caddy`); the
router's syslog and the apps' logs are to follow. Why VictoriaLogs, and the
steps: `../security/ingress-logging.md`.

| | |
|---|---|
| Host | M900 Proxmox, LXC **111** `hosted-victorialogs-m900` @ **192.168.1.251** |
| Web UI | `https://logs.gsej.co.uk/select/vmui/` (**LAN only**, basic auth; HTTPS through hosted-caddy). Also plain `http://192.168.1.251:9428/select/vmui/` |
| Ingest / query API | `http://192.168.1.251:9428` (basic auth) |
| Syslog | UDP `192.168.1.251:514` (**no login**; the UniFi router sends here; relayed by Vector) |
| Retention | 30 days, and at most 8 GiB on the 10 GB data volume (oldest days dropped first) |
| Software | VictoriaLogs v1.55.0 and Vector 0.63.0, in Docker |

## Layout

| Path | What |
|---|---|
| `infra/` | Terraform (bpg/proxmox, `m900` workspace): the LXC, plus a 10 GB volume for the logs at `/opt/hosted-victorialogs-data/storage` |
| `ansible/` | Installs Docker, clones this repo, delivers `.env`, starts VictoriaLogs and Vector, restarts Vector when the repo changed, waits for `/health` and checks the UI refuses anonymous requests |
| `docker-compose.yml` | The VictoriaLogs container (pinned image, retention, disk cap, port `9428`) and the Vector container (syslog on UDP `514`) |
| `vector/vector.yaml` | Vector's config: receives the router's syslog, parses the CEF into `cef.*` fields, sets `_msg` and `_time`, sends it on to VictoriaLogs |

## What sends logs here

| Source | `source` field | Shipped by | Repo |
|---|---|---|---|
| Caddy's access log (every request through the WAN 443 forward) | `caddy-access` | Vector on `.227` | `../hosted-caddy` |
| Caddy's own log (errors, certificates) | `caddy` | Vector on `.227` | `../hosted-caddy` |
| UniFi router: IDS/IPS detections, firewall and admin events (CEF, parsed into `cef.*` fields; the event text in `_msg`) | `router` | The router's SIEM / Activity Logging setting, via the Vector container here | `../ubiquiti-network` |

Use `:=` for an exact match: `source:caddy` also matches `caddy-access`.

## Access

Everything on `:9428` except `/health` needs the basic-auth login: the web UI,
queries and **log ingestion**. So each log shipper needs the same login. The
port isn't routed by hosted-caddy, so it's reachable from the LAN only.

Vector, in its own container, receives the router's syslog and sends it on to
VictoriaLogs with the same login, from the same `.env`. VictoriaLogs' built-in
syslog listener isn't used: it left `_msg` empty for UniFi's CEF lines.

The syslog port (UDP 514) has **no login**: syslog doesn't support one. Anything
on the LAN could send lines there, so each line gets a `remote_ip` field: the
router's are `remote_ip:=192.168.1.1`. A firewall rule allowing only the router
was considered and left out (2026-12-08); revisit with the DMZ/VLAN work.

## Secrets

No secrets are stored in this repo or as files on the control machine. The scripts
read them from **KeePassXC** through Secret Service (`secret-tool`), and the SSH deploy
key comes from KeePassXC's SSH agent. KeePassXC must be unlocked. Setting KeePassXC up
is covered in the `osinstall` repo: `linux/arch/common/keepassxc.md`.

| KeePassXC entry (`homelab` group) | What | Used by |
|---|---|---|
| `hosted-victorialogs.logs.password` | Basic-auth password (user `logs`, `victorialogs_http_username`). Shared with the log shippers (hosted-caddy's Vector) and hosted-grafana. | `deploy.sh` → `.env` on the box (VictoriaLogs and its Vector relay); `scripts/vlq` |
| `hosted-victorialogs.deploy-key` | SSH deploy private key, as an attachment loaded into the agent. The public half is committed as `ansible/secrets/deploy_key.pub`. | Ansible (SSH); Terraform injects the public key |
| `proxmox-m900.root.password` | Proxmox `root@pam` password | `infra/plan-m900.sh`, `infra/apply-m900.sh` |

To add a Secret Service entry on a new machine (it prompts for the value, input hidden):

```bash
secret-tool store --label=hosted-victorialogs.logs.password Title hosted-victorialogs.logs.password
secret-tool store --label=proxmox-m900.root.password Title proxmox-m900.root.password
```

Check one is there without printing it:
`secret-tool lookup Title hosted-victorialogs.logs.password >/dev/null && echo found`.

The deploy key is added in the KeePassXC UI: attach the private key to the entry, then on
its **SSH Agent** tab select that attachment. Check with `ssh-add -l` (`hosted-victorialogs-lxc`).

Changing the password: update the KeePassXC entry, then redeploy this repo and every
repo that uses it (hosted-caddy, hosted-grafana).

## First build

1. Create the KeePassXC entries in [Secrets](#secrets): a real password for
   `hosted-victorialogs.logs.password`, and the deploy key.
2. `terraform -chdir=infra init`, then `infra/plan-m900.sh` and
   `infra/apply-m900.sh`: creates the LXC.
3. Push this repo, then `./deploy.sh`: installs Docker and starts VictoriaLogs.
4. Open the web UI and log in.

## Day to day

- **Redeploy** (after pushing): `./deploy.sh`. A changed `.env` (e.g. a new password)
  recreates the containers.
- **Searching:** the web UI takes [LogsQL](https://docs.victoriametrics.com/victorialogs/logsql/),
  for example `_time:1h status:>=400`.
- **Changing the router relay:** edit `vector/vector.yaml`, push and deploy; the
  playbook restarts Vector when the repo changed. Check it first with
  `docker run --rm -e VECTOR_DANGEROUSLY_ALLOW_ENV_VAR_INTERPOLATION=true -e httpAuth_username=u -e httpAuth_password=p -v "$PWD/vector:/etc/vector:ro" timberio/vector:0.63.0-debian validate --no-environment`.
- **Upgrading VictoriaLogs:** change the image tag in `docker-compose.yml`, read the
  [changelog](https://docs.victoriametrics.com/victorialogs/changelog/) for every
  version in between, then push and deploy.
- **Retention:** `-retentionPeriod` and `-retention.maxDiskSpaceUsageBytes` in
  `docker-compose.yml`. Keep the disk cap below the volume size (`data_size_gb`
  in `infra/`).

## Querying from the command line

The `scripts/` folder holds ready-made queries. They read the password from
KeePassXC (`hosted-victorialogs.logs.password`; KeePassXC must be unlocked) and need `curl`
and `jq`. Times are shown in local time.
Each script prints its usage with `-h`.

| Script | Shows |
|---|---|
| `scripts/vlq '<LogsQL>'` | Runs any [LogsQL](https://docs.victoriametrics.com/victorialogs/logsql/) query; one JSON object per line. The others build on it. |
| `scripts/app-stalls.sh [window]` | App stalls: bursts where several different requests arrive many times over on one connection within a second, meaning the phone's requests were stuck and then sent all at once. With the idle time before each burst. |
| `scripts/app-timeline.sh [from] [to]` | Requests to the apps per minute, by host, status, HTTP version and client IP. Client `192.168.1.1` means the request came in via the router's NAT loopback (hairpin). Since the router's local DNS records (2026-12-09) home devices show their own IP, so `192.168.1.1` now means a device isn't using the router's DNS (e.g. Private DNS or Chrome secure DNS set to a provider). |
| `scripts/errors.sh [window]` | Caddy 5xx responses, and warnings and errors from Caddy's own log. |
| `scripts/unauthorized.sh [window]` | Caddy 401 (unauthorised) responses: host, method, URI, client IP and user agent. Default window 48h. |

Windows are a duration (`1h`, `24h`, `7d`) or a time `date -d` understands
(`09:00`, `"yesterday 18:00"`). For example: `scripts/app-stalls.sh 7d`,
`scripts/app-timeline.sh 09:10 09:20`.

## Backups

The data volume has `backup = true`, so the proxmox repo's `backup-full.sh`
(vzdump) includes the logs.
