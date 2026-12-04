#!/bin/bash
source "$(dirname "$0")/../helpers.sh"
set -e
export CURL_TIMEOUT=10

function embeddings_api_ready() {
    exe \
    curl -X POST 'http://localhost:8000/clip/text/' -H 'Content-Type: application/json' \
        -d '{"output_format":"float_list","separator":"string","normalize":true,"text":"health check"}'
    response_ok
}

wait_until "${EMBEDDINGS_WAIT_TIMEOUT:-600}" "Timed out waiting for the embeddings API." embeddings_api_ready
