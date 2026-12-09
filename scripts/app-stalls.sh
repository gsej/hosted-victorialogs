#!/usr/bin/env bash
# Find app stalls: bursts where Caddy received several copies of each of several
# different requests on one connection within a second. That happens when the
# phone's requests were stuck (e.g. on a dead connection) and then all arrive at
# once on a new one. (One request repeated alone is normal: some pages poll.)
#
#   scripts/app-stalls.sh [window] [min-copies]
#
# window: a duration (1h, 24h, 7d; default 24h) or any time `date -d` understands
# (e.g. "09:00", "yesterday 18:00"), meaning from then until now.
# min-copies: how many copies of a request count as repeated (default 3); a burst
# needs at least 2 different repeated requests.
# Times are shown in local time.
set -euo pipefail
here=$(dirname "${BASH_SOURCE[0]}")

if [[ ${1:-} == -h || ${1:-} == --help ]]; then sed -n '2,13p' "$0" | sed 's/^# \{0,1\}//'; exit 0; fi

window=${1:-24h}
min=${2:-3}
if [[ $window =~ ^[0-9]+[smhdw]$ ]]; then
  tf="_time:$window"
else
  tf="_time:>=$(date -u -d "$window" +%FT%TZ)"
fi

apps='source:=caddy-access request.host:~"^(me-|auth\\.)"'
local_time='sub("\\.[0-9]+";"") | fromdateiso8601 | strflocaltime("%Y-%m-%d %H:%M:%S")'

bursts=$("$here/vlq" "$tf $apps
  | stats by (_time:1s, request.host, request.remote_port, request.uri) count() as n
  | filter n:>=$min
  | stats by (_time, request.host, request.remote_port) count() as uris, sum(n) as copies, max(n) as most
  | filter uris:>=2
  | sort by (_time)")

if [[ -z $bursts ]]; then
  echo "No bursts (2+ requests with $min+ copies each) in $window."
  exit 0
fi

printf '%-19s  %-24s %6s %7s %7s  %s\n' TIME HOST CONN URIS COPIES "IDLE BEFORE (last request, other connection)"
while IFS= read -r line; do
  t=$(jq -r '._time' <<<"$line")
  host=$(jq -r '."request.host"' <<<"$line")
  port=$(jq -r '."request.remote_port"' <<<"$line")
  # The last request to the same host on another connection before this burst.
  prev=$("$here/vlq" "_time:<$t source:=caddy-access request.host:=\"$host\" -request.remote_port:=$port
    | sort by (_time desc) | limit 1 | fields _time, _msg")
  if [[ -n $prev ]]; then
    gap=$(( $(date -d "$t" +%s) - $(date -d "$(jq -r '._time' <<<"$prev")" +%s) ))
    idle="${gap}s ($(jq -r "._time | $local_time" <<<"$prev"): $(jq -r '._msg' <<<"$prev"))"
  else
    idle="-"
  fi
  printf '%-19s  %-24s %6s %7s %7s  %s\n' \
    "$(jq -r "._time | $local_time" <<<"$line")" "$host" "$port" \
    "$(jq -r '.uris' <<<"$line")" "$(jq -r '.copies' <<<"$line")" "$idle"
done <<<"$bursts"
