#!/usr/bin/env bash
set -uo pipefail
cd "$(dirname "$0")/.."
LOGD=logs/03_cache

run() {
	local id="$1"
	df="$2"
	t0=$(date +%s%3N)
	docker build --progress=plain -f "$df" -t "kpz-app:$id" . >"$LOGD/$1.txt" 2>&1
	t1=$(date +%s%3N)
	printf '%-6s df=%-16s cached=%-3s time=%ss  ' \
		"$id" "$df" "$(grep -c 'CACHED$' "$LOGD/$1.txt")" \
		"$(awk -v a="$t0" -v b="$t1" 'BEGIN{printf "%.1f", (b-a)/1000}')"
	grep -E '^#[0-9]+ DONE [0-9.]+s' "$LOGD/$1.txt" | tail -3 | tr '\n' ' '
	echo
}

# три послідовні зміни лише константи version у main.go: кеш-modulів має лишатися CACHED
for x in 4 5 6; do
	sed -i "s/umber-[0-9]*/umber-$x/" app/main.go
	run "3.3x$x" Dockerfile
done
# те саме, але з поганим порядком інструкцій: go mod download щоразу перевиконується
for x in 7 8 9; do
	sed -i "s/umber-[0-9]*/umber-$x/" app/main.go
	run "3.4x$x" Dockerfile.bad
done
sed -i "s/umber-[0-9]*/umber-1/" app/main.go
grep -n 'const version' app/main.go
