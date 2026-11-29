#!/usr/bin/env bash
set -uo pipefail
cd "$(dirname "$0")/.."

LOGD=logs/03_cache
run() {
  local id="$1" df="$2" t0 t1
  t0=$(date +%s%3N)
  docker build --progress=plain -f "$df" -t "kpz-app:$id" . > "$LOGD/$1.txt" 2>&1
  t1=$(date +%s%3N)
  printf '%-6s df=%-16s cached=%-3s time=%ss\n' \
    "$id" "$df" "$(grep -c 'CACHED$' "$LOGD/$1.txt")" \
    "$(awk -v a="$t0" -v b="$t1" 'BEGIN{printf "%.1f", (b-a)/1000}')"
}

echo "3.4b перша збірка з Dockerfile.bad (поточний джерело = umber-1)"
run 3.4b Dockerfile.bad

sed -i 's/umber-1/umber-3/' app/main.go
grep -n 'const version' app/main.go
echo "3.4c друга збірка з Dockerfile.bad, змінено лише main.go"
run 3.4c Dockerfile.bad

sed -i 's/umber-3/umber-1/' app/main.go
grep -n 'const version' app/main.go

node scripts/03_table.mjs 3.4b 3.4c
