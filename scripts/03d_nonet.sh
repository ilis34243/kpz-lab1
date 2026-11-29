#!/usr/bin/env bash
set -uo pipefail
cd "$(dirname "$0")/.."
LOGD=logs/03_cache

sed -i 's/umber-[0-9]*/umber-88/' app/main.go
docker build --network=none --progress=plain -f Dockerfile.bad -t kpz-app:03d . >"$LOGD/03d_nonet.txt" 2>&1
echo "exit=$?" >>"$LOGD/03d_nonet.txt"
sed -i 's/umber-88/umber-1/' app/main.go
grep -E 'proxy.golang.org|ERROR|exit=' "$LOGD/03d_nonet.txt" | head -6
