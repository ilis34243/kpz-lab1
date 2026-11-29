#!/usr/bin/env bash
set -uo pipefail
cd "$(dirname "$0")/.."

{
	for pair in "kpz-app:single single" "kpz-app:multi multi"; do
		set -- $pair
		tag="$1"
		id="$2"
		name="fs-$2"
		f="logs/04_fs_${id}.txt"
		if [ ! -s "$f" ]; then
			docker rm -f "$name" >/dev/null 2>&1
			docker create --name "$name" "$tag" >/dev/null
			docker export "$name" | tar -t >"$f" 2>/dev/null
			docker rm -f "$name" >/dev/null
		fi
		echo "=== $tag ($(wc -l <"$f") записів) ==="
		for p in usr/local/go usr/bin/sh usr/bin/bash usr/bin/gcc root/.cache/go-build go/pkg/mod kpz-app etc/passwd etc/ssl/certs; do
			n=$(grep -c "^${p}/\|^${p}$" "$f")
			printf '  %-24s %s\n' "$p" "$([ "$n" -gt 0 ] && echo "є ($n)" || echo "ВІДСУТНЄ")"
		done
	done
} | tee logs/04_fs_compare.txt
