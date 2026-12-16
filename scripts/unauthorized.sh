#!/usr/bin/env bash
# Caddy 401 (unauthorised) responses: host, method, URI, client IP and user agent.
#
#   scripts/unauthorized.sh [window]
#
# window: a duration (1h, 24h, 7d; default 48h) or any time `date -d` understands,
# meaning from then until now. Times are local.
set -euo pipefail
here=$(dirname "${BASH_SOURCE[0]}")

if [[ ${1:-} == -h || ${1:-} == --help ]]; then sed -n '2,7p' "$0" | sed 's/^# \{0,1\}//'; exit 0; fi

window=${1:-48h}
if [[ $window =~ ^[0-9]+[smhdw]$ ]]; then
  tf="_time:$window"
else
  tf="_time:>=$(date -u -d "$window" +%FT%TZ)"
fi

local_time='sub("\\.[0-9]+";"") | fromdateiso8601 | strflocaltime("%Y-%m-%d %H:%M:%S")'

out=$("$here/vlq" "$tf source:=caddy-access status:=401
  | sort by (_time)
  | fields _time, request.host, request.method, request.uri, request.remote_ip, request.headers.User-Agent")
if [[ -z $out ]]; then
  echo "No 401 responses in $window."
  exit 0
fi
jq -r "[(._time | $local_time), (.\"request.host\" // \"-\"), (.\"request.method\" // \"-\"), (.\"request.uri\" // \"-\"),
  (.\"request.remote_ip\" // \"-\"), ((.\"request.headers.User-Agent\" // \"[]\") | fromjson? // . | if type == \"array\" then join(\" \") else . end | if . == \"\" then \"-\" else . end)] | @tsv" <<<"$out"
