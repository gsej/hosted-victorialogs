#!/usr/bin/env bash
# Per-minute summary of requests to the apps (me-* and auth) through Caddy.
#
#   scripts/app-timeline.sh [from] [to]
#
# from/to: anything `date -d` understands ("09:00", "today 07:30", "2026-12-09 09:10");
# from may also be a duration (1h, 24h). Default: the last hour. Times are local.
# CLIENT 192.168.1.1 means the request came in via the router's NAT loopback
# (hairpin); a device's own LAN address means it came straight to Caddy.
set -euo pipefail
here=$(dirname "${BASH_SOURCE[0]}")

if [[ ${1:-} == -h || ${1:-} == --help ]]; then sed -n '2,9p' "$0" | sed 's/^# \{0,1\}//'; exit 0; fi

from=${1:-1h}
iso() { date -u -d "$1" +%FT%TZ; }
if [[ $from =~ ^[0-9]+[smhdw]$ ]]; then
  [[ -z ${2:-} ]] || { echo "app-timeline: use a time, not a duration, with 'to'" >&2; exit 2; }
  tf="_time:$from"
elif [[ -n ${2:-} ]]; then
  tf="_time:[$(iso "$from"), $(iso "$2")]"
else
  tf="_time:>=$(iso "$from")"
fi

local_time='sub("\\.[0-9]+";"") | fromdateiso8601 | strflocaltime("%Y-%m-%d %H:%M")'

{
  echo "MINUTE HOST STATUS PROTO CLIENT COUNT"
  "$here/vlq" "$tf source:=caddy-access request.host:~\"^(me-|auth\\\\.)\"
    | stats by (_time:1m, request.host, status, request.proto, request.remote_ip) count() as n
    | sort by (_time, request.host, status)" |
  jq -r "[(._time | $local_time | sub(\" \";\"_\")), .\"request.host\", .status, .\"request.proto\", .\"request.remote_ip\", .n] | @tsv"
} | column -t
