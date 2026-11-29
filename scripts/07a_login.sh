#!/usr/bin/env bash
# Запускати ВЛАСНОРУЧ у терміналі (Git Bash): сесія ghcr.io залишається в cridential helper Docker Desktop.
set -uo pipefail
LOGIN=ilis34243

echo "### ghcr.io: PAT із scope write:packages (+ read:packages). Символи не відображаються."
read -r -s -p "PAT: " PAT
printf '%s' "$PAT" | docker login ghcr.io -u "$LOGIN" --password-stdin
rc=$?
unset PAT
if [ $rc -eq 0 ]; then
	echo "вхід виконано — тепер можна запускати scripts/07_publish.sh"
else
	echo "вхід НЕ виконано (код $rc): перевірте scope токена"
fi
exit $rc
