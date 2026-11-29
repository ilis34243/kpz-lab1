#!/usr/bin/env bash
set -uo pipefail
cd "$(dirname "$0")/.."
export MSYS_NO_PATHCONV=1
LOG=logs/01c_nspid.txt
: > "$LOG"

docker rm -f probe3 >/dev/null 2>&1
docker run -d --name probe3 alpine:3.20 sleep 600 >/dev/null
CID=$(docker inspect -f '{{.Id}}' probe3)
HPID=$(docker inspect -f '{{.State.Pid}}' probe3)

{
	echo "$ docker inspect -f '{{.State.Pid}}' probe3  ->  $HPID"
	echo "$ docker top probe3"
	docker top probe3
	echo "$ docker exec probe3 ps -o pid,ppid,args"
	docker exec probe3 ps -o pid,ppid,args
} >>"$LOG" 2>&1

INNER='
for d in /proc/[0-9]*; do
  if tr "\0" " " < "$d/cmdline" 2>/dev/null | grep -q "containerd-shim-runc-v2 -namespace moby -id '"$CID"'"; then
    p=${d#/proc/}
    break
  fi
done
echo "shim (контейнер $1): PID у namespace цього шелу = $p"
grep -E "^(Name|PPid|NSpid)" /proc/"$p"/status
c=$(cat /proc/"$p"/task/"$p"/children | tr " " "\n" | head -1)
echo "main-процес контейнера: PID у namespace цього шелу = $c"
grep -E "^(Name|PPid|NSpid)" /proc/"$c"/status
'
printf '%s' "$INNER" | wsl.exe -d docker-desktop -u root sh -s -- "$CID" >>"$LOG" 2>&1

cat "$LOG"
