#!/usr/bin/env bash
# Usage: scripts/port-forward.sh [start|stop|status]
# Starts background kubectl port-forwards for lakehouse services; logs to .pf/<name>.log (stdout+stderr).
# Add new entries to FORWARDS as each phase is deployed.
set -u
DIR="$(cd "$(dirname "$0")/.." && pwd)"
PF="$DIR/.pf"; mkdir -p "$PF"

# name|namespace|service|local:remote
FORWARDS=(
  "trino|warehouse|svc/trino|8080:8080"
  "minio-console|storage|svc/minio|9001:9001"
  "minio-s3|storage|svc/minio|9000:9000"
  "lakekeeper|storage|svc/lakekeeper|8181:8181"
)

start() {
  for f in "${FORWARDS[@]}"; do
    IFS='|' read -r name ns svc ports <<<"$f"
    if [ -f "$PF/$name.pid" ] && kill -0 "$(cat "$PF/$name.pid")" 2>/dev/null; then
      echo "= $name already running (pid $(cat "$PF/$name.pid"))"; continue; fi
    if ! kubectl -n "$ns" get "$svc" >/dev/null 2>&1; then echo "- $name skipped ($ns/$svc not found)"; continue; fi
    # retry loop so the forward survives pod restarts
    nohup perl -MPOSIX -e 'POSIX::setsid(); exec @ARGV' bash -c "while true; do echo \"[\$(date '+%F %T')] start $name\"; kubectl -n $ns port-forward $svc $ports --address 127.0.0.1; echo \"[\$(date '+%F %T')] exited, retry in 3s\"; sleep 3; done" \
      >>"$PF/$name.log" 2>&1 </dev/null &
    echo $! >"$PF/$name.pid"; disown
    echo "+ $name  localhost:${ports%%:*}  (pid $!, log .pf/$name.log)"
  done
}

stop() {
  for p in "$PF"/*.pid; do
    [ -e "$p" ] || continue
    pid=$(cat "$p")
    pkill -P "$pid" 2>/dev/null; kill "$pid" 2>/dev/null
    rm -f "$p"; echo "stopped $(basename "$p" .pid)"
  done
}

status() {
  for p in "$PF"/*.pid; do
    [ -e "$p" ] || { echo "none running"; return; }
    n=$(basename "$p" .pid)
    kill -0 "$(cat "$p")" 2>/dev/null && echo "UP   $n" || echo "DEAD $n"
  done
}

case "${1:-start}" in start) start;; stop) stop;; status) status;; *) echo "usage: $0 [start|stop|status]"; exit 1;; esac
