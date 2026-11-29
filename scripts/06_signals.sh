#!/usr/bin/env bash
set -uo pipefail
cd "$(dirname "$0")/.."
export MSYS_NO_PATHCONV=1
LOG=logs/06_signals.txt
: > "$LOG"

run_case() {
  local id="$1" name="$2"
  shift 2
  docker rm -f "$name" >/dev/null 2>&1
  echo "### $id: docker run -d --name $name $*" >> "$LOG"
  docker run -d --name "$name" "$@" >> "$LOG" 2>&1
  sleep 2
  echo "--- docker top $name" >> "$LOG"
  docker top "$name" >> "$LOG" 2>&1
  echo "--- ps всередині контейнера" >> "$LOG"
  docker exec "$name" ps -o pid,ppid,args 2>&1 | tee -a "$LOG"
  local t0 t1
  t0=$(date +%s%3N)
  docker stop -t 10 "$name" >> "$LOG" 2>&1
  t1=$(date +%s%3N)
  printf '%s | час зупинки %.1f с | ExitCode=%s | Signal=%s\n' \
    "$id" "$(awk -v a="$t0" -v b="$t1" 'BEGIN{print (b-a)/1000}')" \
    "$(docker inspect -f '{{.State.ExitCode}}' "$name")" \
    "$(docker inspect -f '{{.State.Status}}' "$name")" >> "$LOG"
  echo >> "$LOG"
}

run_case "А exec-форма" sigA alpine:3.20 sleep 600
run_case "Б через shell" sigB alpine:3.20 sh -c 'sleep 600; echo bye'
run_case "В з --init" sigC --init alpine:3.20 sleep 600
run_case "Г --init + shell" sigD --init alpine:3.20 sh -c 'sleep 600; echo bye'

echo "### контроль: сигнал, надісланий вручну процесу під PID 1 (форма А)" >> "$LOG"
docker rm -f sigE >/dev/null 2>&1
docker run -d --name sigE alpine:3.20 sleep 600 >> "$LOG" 2>&1
sleep 2
for sig in SIGTERM SIGINT SIGHUP; do
  docker kill --signal="$sig" sigE >> "$LOG" 2>&1
  sleep 1
  echo "після $sig running=$(docker inspect -f '{{.State.Running}}' sigE)" >> "$LOG"
done
docker kill --signal=SIGKILL sigE >> "$LOG" 2>&1
sleep 1
echo "після SIGKILL running=$(docker inspect -f '{{.State.Running}}' sigE) ExitCode=$(docker inspect -f '{{.State.ExitCode}}' sigE)" >> "$LOG"
docker rm -f sigE >> "$LOG" 2>&1

echo >> "$LOG"
echo "### контроль: застосунок kpz-app (Go) як PID 1, форма В" >> "$LOG"
docker rm -f sigF >/dev/null 2>&1
docker run -d --name sigF --init -p 8081:5838 kpz-app:multi >> "$LOG" 2>&1
sleep 2
t0=$(date +%s%3N); docker stop -t 10 sigF >> "$LOG" 2>&1; t1=$(date +%s%3N)
printf 'Go-застосунок з --init | час зупинки %.1f с | ExitCode=%s\n' \
  "$(awk -v a="$t0" -v b="$t1" 'BEGIN{print (b-a)/1000}')" \
  "$(docker inspect -f '{{.State.ExitCode}}' sigF)" >> "$LOG"
docker rm -f sigF >> "$LOG" 2>&1

cat "$LOG"
