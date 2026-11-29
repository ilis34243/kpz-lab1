#!/usr/bin/env bash
set -uo pipefail
cd "$(dirname "$0")/.."

LOGD=logs/03_cache
mkdir -p "$LOGD"
: > "$LOGD/summary.txt"

run() {
  local id="$1" df="$2" extra="$3" out="$LOGD/$1.txt" t0 t1
  t0=$(date +%s%3N)
  docker build --progress=plain -f "$df" -t "kpz-app:$id" $extra . > "$out" 2>&1
  t1=$(date +%s%3N)
  printf '%-4s df=%-16s cached=%-3s done=%-3s time=%ss\n' \
    "$id" "$df" \
    "$(grep -c 'CACHED$' "$out")" \
    "$(grep -cE '^#[0-9]+ [0-9.]+s DONE' "$out")" \
    "$(awk -v a="$t0" -v b="$t1" 'BEGIN{printf "%.1f", (b-a)/1000}')" >> "$LOGD/summary.txt"
}

echo "=== 3.1 перша збірка (--no-cache), Dockerfile ==="
run 3.1 Dockerfile --no-cache

echo "=== 3.2 повторна збірка без змін, Dockerfile ==="
run 3.2 Dockerfile ""

sed -i 's/umber-1/umber-2/' app/main.go
grep -n 'const version' app/main.go

echo "=== 3.3 змінено одне значення в main.go, Dockerfile ==="
run 3.3 Dockerfile ""

echo "=== 3.4 те саме джерело, Dockerfile.bad ==="
run 3.4 Dockerfile.bad ""

sed -i 's/umber-2/umber-1/' app/main.go
grep -n 'const version' app/main.go

cat "$LOGD/summary.txt"
