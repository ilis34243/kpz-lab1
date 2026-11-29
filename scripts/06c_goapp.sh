#!/usr/bin/env bash
set -uo pipefail
cd "$(dirname "$0")/.."
export MSYS_NO_PATHCONV=1
LOG=logs/06c_goapp.txt
: > "$LOG"

meas() {
  local id="$1" name="$2"
  shift 2
  docker rm -f "$name" >/dev/null 2>&1
  echo "### $id: docker run -d --name $name $*" >> "$LOG"
  docker run -d --name "$name" "$@" >> "$LOG" 2>&1
  sleep 2
  curl -s http://localhost:8081/ >> "$LOG" 2>&1
  echo >> "$LOG"
  local t0 t1
  t0=$(date +%s%3N)
  docker stop -t 10 "$name" >> "$LOG" 2>&1
  t1=$(date +%s%3N)
  printf '%s | час зупинки %.1f с | ExitCode=%s | Status=%s\n' \
    "$id" "$(awk -v a="$t0" -v b="$t1" 'BEGIN{print (b-a)/1000}')" \
    "$(docker inspect -f '{{.State.ExitCode}}' "$name")" \
    "$(docker inspect -f '{{.State.Status}}' "$name")" >> "$LOG"
  echo "--- stdout контейнера" >> "$LOG"
  docker logs "$name" >> "$LOG" 2>&1
  echo >> "$LOG"
}

meas "Go-застосунок без --init" goA -p 8081:5838 kpz-app:multi
meas "Go-застосунок з --init" goB --init -p 8081:5838 kpz-app:multi

docker rm -f goA goB >> "$LOG" 2>&1
cat "$LOG"
