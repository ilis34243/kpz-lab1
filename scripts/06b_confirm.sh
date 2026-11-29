#!/usr/bin/env bash
set -uo pipefail
cd "$(dirname "$0")/.."
export MSYS_NO_PATHCONV=1
LOG=logs/06b_confirm.txt
: > "$LOG"

snapshot() {
  local name="$1" label="$2"
  echo "--- $label: docker top $name" >> "$LOG"
  docker top "$name" 2>&1 | awk 'NR==1 || $2 !~ /^0$/' >> "$LOG"
  echo "--- $label: ps всередині" >> "$LOG"
  docker exec "$name" ps -o pid,ppid,args 2>>"$LOG"
}

probe() {
  local id="$1" name="$2"
  shift 2
  docker rm -f "$name" >/dev/null 2>&1
  echo "### $id" >> "$LOG"
  docker run -d --name "$name" "$@" >> "$LOG" 2>&1
  sleep 2
  snapshot "$name" "до сигналу"
  docker kill --signal=SIGTERM "$name" >> "$LOG" 2>&1
  sleep 2
  snapshot "$name" "через 2 с після SIGTERM (PID 1)"
  echo "running=$(docker inspect -f '{{.State.Running}}' "$name")" >> "$LOG"
  echo >> "$LOG"
}

probe "Б: шел як PID 1" shG alpine:3.20 sh -c 'sleep 600; echo bye'
probe "Г: --init + шел" shH --init alpine:3.20 sh -c 'sleep 600; echo bye'
probe "Д: Go-застосунок без --init" shI kpz-app:multi

docker rm -f shG shH shI >/dev/null 2>&1
cat "$LOG"
