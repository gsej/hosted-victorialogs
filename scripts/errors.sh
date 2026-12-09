#!/usr/bin/env bash
# Caddy 5xx responses, plus warnings and errors from Caddy's own log.
#
#   scripts/errors.sh [window]
#
# window: a duration (1h, 24h, 7d; default 24h) or any time `date -d` understands,
# meaning from then until now. Times are local.
set -euo pipefail
here=$(dirname "${BASH_SOURCE[0]}")

if [[ ${1:-} == -h || ${1:-} == --help ]]; then sed -n '2,7p' "$0" | sed 's/^# \{0,1\}//'; exit 0; fi

window=${1:-24h}
if [[ $window =~ ^[0-9]+[smhdw]$ ]]; then
  tf="_time:$window"
else
  tf="_time:>=$(date -u -d "$window" +%FT%TZ)"
fi

local_time='sub("\\.[0-9]+";"") | fromdateiso8601 | strflocaltime("%Y-%m-%d %H:%M:%S")'

out=$("$here/vlq" "$tf ((source:=caddy-access status:>=500) or (source:=caddy level:in(warn, error)))
  | sort by (_time) | fields _time, source, level, _msg")
if [[ -z $out ]]; then
  echo "No Caddy 5xx responses or warnings/errors in $window."
  exit 0
fi
jq -r "[(._time | $local_time), .source, (.level // \"-\"), ._msg] | @tsv" <<<"$out"
