#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export MSYS_NO_PATHCONV=1
docker run --rm -v "$PWD:/src" -w /src -e CGO_ENABLED=0 -e GOOS=linux golang:1.27 \
  go build -trimpath -ldflags="-s -w" -o /src/alloc-linux .
ls -l alloc-linux
