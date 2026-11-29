#!/usr/bin/env bash
set -uo pipefail
cd "$(dirname "$0")/.."
export MSYS_NO_PATHCONV=1
LOG=logs/07b_clean_pull.txt
mkdir -p logs

REPO=ghcr.io/ilis34243/kpz-app
D1=sha256:380a10dd647717afb9b0d7d30763a0f09a8a1d97760785be79a89a0e92b77853
D2=sha256:cbbf875e9bd2b97f49ab60190691d6d82217d407a7deb62329c69cc249b577ee
D2_TAG=a0e331d

{
	echo "=== 7.1b пуш тига з номером коміту ($D2_TAG)"
	docker tag kpz-app:multi "$REPO:$D2_TAG"
	docker push "$REPO:$D2_TAG"

	echo "=== стан до видалення"
	docker images --digests --format '{{.Repository}}:{{.Tag}} {{.Digest}} {{.ID}}' "$REPO"

	echo "=== видаляю обидві локальні копії реєстру (збірку kpz-app:multi не чіпаю)"
	docker rmi "$REPO:demo" "$REPO@$D1" "$REPO@$D2" 2>&1 | tail -4

	echo "=== 7.3a pull за першим дайджестом ($D1)"
	docker pull "$REPO@$D1"
	docker run -d --name d1 -p 8082:5838 "$REPO@$D1" >/dev/null
	sleep 2
	echo "відповідь: $(curl -s http://localhost:8082/)"
	docker rm -f d1 >/dev/null

	echo "=== 7.3b pull за тегом demo"
	docker pull "$REPO:demo"
	docker run -d --name d2 -p 8083:5838 "$REPO:demo" >/dev/null
	sleep 2
	echo "відповідь: $(curl -s http://localhost:8083/)"
	docker rm -f d2 >/dev/null

	echo "=== 7.4 що лежить у реєстрі: маніфести обох тегів безпосередньо з ghcr.io"
	for T in demo "$D2_TAG"; do
		echo "-- тег $T"
		docker buildx imagetools inspect "$REPO:$T" | grep -E 'Digest|MediaType|Platform'
	done
} 2>&1 | tee "$LOG"
