#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")"

printf '%-18s %-18s %-12s %s\n' SERVICE VERSION STATUS COMMIT
expected=""
failed=0
for service in api_processor file_watcher pdf_processor xslt_processor; do
    id=$(docker compose ps -a -q "$service")
    if [[ -z "$id" ]]; then
        printf '%-18s %-18s %-12s %s\n' "$service" "-" missing "-"
        failed=1
        continue
    fi
    if [[ "$id" == *$'\n'* ]]; then
        echo "$service: multiple containers; cannot determine a single version" >&2
        failed=1
        continue
    fi
    info=$(docker inspect --format '{{index .Config.Labels "org.opencontainers.image.version"}}|{{.State.Status}}|{{index .Config.Labels "org.opencontainers.image.revision"}}' "$id")
    IFS='|' read -r version status revision <<< "$info"
    printf '%-18s %-18s %-12s %s\n' "$service" "${version:-unknown}" "$status" "${revision:0:12}"
    if [[ -z "$version" || -z "$revision" || "$version" == "<no value>" || "$revision" == "<no value>" || "$status" != running ]]; then
        failed=1
        continue
    fi
    identity="$version:$revision"
    if [[ -z "$expected" ]]; then
        expected="$identity"
    elif [[ "$expected" != "$identity" ]]; then
        failed=1
    fi
done
if (( failed )); then
    echo "WARNING: missing, stopped, unlabelled or mismatched containers." >&2
    exit 1
fi
echo "OK: all four services are running the same version and revision."
