#!/bin/bash
source "$(dirname "$0")/../helpers.sh"
set -e
export CURL_TIMEOUT=10
deadline=$((SECONDS + ${EMBEDDINGS_WAIT_TIMEOUT:-600}))
while true; do
    exe >/dev/null \
    curl -X POST 'http://localhost:8000/clip/text/' -H 'Content-Type: application/json' \
        -d '{"output_format":"float_list","separator":"string","normalize":true,"text":"health check"}'
    if response_ok; then
        break
    fi
    if (( SECONDS >= deadline )); then
        log_red "Timed out waiting for the embeddings API."
    fi
    printf '.'
    sleep 5
done
echo
