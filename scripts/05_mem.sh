#!/usr/bin/env bash
set -uo pipefail
cd "$(dirname "$0")/.."
export MSYS_NO_PATHCONV=1

LIMIT=${MEM_LIMIT_MB:-64}
BIN="$PWD/tools/alloc"
LOG=logs/05_mem.txt
: > "$LOG"

one() {
  local n="$1" name="$2"
  docker rm -f "$name" >/dev/null 2>&1
  docker run -d --name "$name" --memory "${LIMIT}m" \
    -v "$BIN:/t:ro" --entrypoint /t/alloc-linux \
    alpine:3.20 "$n" > /dev/null
  local rc
  for _ in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20; do
    st=$(docker inspect -f '{{.State.Running}}' "$name")
    [ "$st" = "false" ] && break
    sleep 1
  done
  rc=$(docker inspect -f '{{.State.ExitCode}}' "$name")
  printf 'N=%-4s limit=%sM exit=%s oom=%s\n' "$n" "$LIMIT" "$rc" \
    "$(docker inspect -f '{{.State.OOMKilled}} {{.State.Status}}' "$name")" | tee -a "$LOG"
}

echo "### два фіксованих прогони" | tee -a "$LOG"
one $((LIMIT / 2)) half
one $((LIMIT * 2)) oom

echo | tee -a "$LOG"
echo "### docker inspect контейнера oom" | tee -a "$LOG"
docker inspect oom | tee -a "$LOG" > /dev/null
docker inspect -f 'ExitCode={{.State.ExitCode}} OOMKilled={{.State.OOMKilled}} Status={{.State.Status}} Error={{.State.Error}} Memory={{.HostConfig.Memory}}' oom | tee -a "$LOG"

echo | tee -a "$LOG"
echo "### пошук максимального N, що завершується кодом 0" | tee -a "$LOG"
lo=$((LIMIT / 2)); hi=$((LIMIT * 2)); try=0
while [ $((hi - lo)) -gt 1 ]; do
  mid=$(( (lo + hi) / 2 ))
  try=$((try + 1))
  docker rm -f s >/dev/null 2>&1
  docker run --rm --memory "${LIMIT}m" -v "$BIN:/t:ro" \
    --entrypoint /t/alloc-linux alpine:3.20 "$mid" > /dev/null 2>&1
  rc=$?
  printf 'спроба %s: N=%s exit=%s -> %s\n' "$try" "$mid" "$rc" \
    "$([ "$rc" = "0" ] && echo 'нижня межа' || echo 'верхня межа')" | tee -a "$LOG"
  if [ "$rc" = "0" ]; then lo=$mid; else hi=$mid; fi
done
printf 'МАКСИМАЛЬНЕ N = %s МБ (ліміт %s МБ, різниця %s МБ)\n' "$lo" "$LIMIT" "$((LIMIT - lo))" | tee -a "$LOG"
