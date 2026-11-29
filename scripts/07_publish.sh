#!/usr/bin/env bash
set -uo pipefail
cd "$(dirname "$0")/.."
LOG=logs/07_publish.txt
mkdir -p logs

LOGIN=ilis34243
REPO=ghcr.io/$LOGIN/kpz-app

echo "### вхід у ghcr.io: вставити PAT із scope write:packages (символи не відображаються)"
read -r -s -p "PAT: " PAT
printf '%s' "$PAT" | docker login ghcr.io -u "$LOGIN" --password-stdin
unset PAT
echo >> "$LOG"

{
	echo "=== 7.1 тегування і перший push"
	docker tag kpz-app:multi "$REPO:demo"
	docker tag kpz-app:multi "$REPO:$(git rev-parse --short HEAD)"
	docker push "$REPO:demo"
	docker image inspect --format '{{join .RepoDigests "\n"}}' "$REPO:demo"

	echo "=== 7.2 друга публікація того самого тегом demo, але інший вміст"
	sed -i 's/umber-1/umber-9/' app/main.go
	docker build -f Dockerfile.multi -t "$REPO:demo" .
	docker push "$REPO:demo"
	docker image inspect --format '{{join .RepoDigests "\n"}}' "$REPO:demo"
	sed -i 's/umber-9/umber-1/' app/main.go
} 2>&1 | tee "$LOG"

{
	echo "=== 7.3 pull за першим дайджестом"
	D1=$(grep -m1 -o 'sha256:[0-9a-f]\{64\}' "$LOG")
	echo "дайджест: $D1"
	docker rmi "$REPO:demo" >/dev/null 2>&1
	docker pull "$REPO@$D1" >/dev/null
	docker run -d --name bydigest -p 8082:5838 "$REPO@$D1" >/dev/null
	docker run -d --name bytag -p 8083:5838 "$REPO:demo" >/dev/null
	sleep 2
	echo "за дайджестом: $(curl -s http://localhost:8082/)"
	echo "за тегом demo: $(curl -s http://localhost:8083/)"
	docker rm -f bydigest bytag >/dev/null
} 2>&1 | tee -a "$LOG"
