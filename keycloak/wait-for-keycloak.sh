#!/bin/bash
source "$(dirname "$0")/../helpers.sh"
set -e
export CURL_TIMEOUT=10
deadline=$((SECONDS + ${KEYCLOAK_WAIT_TIMEOUT:-300}))
while true; do
    exe >/dev/null \
    curl 'http://keycloak:9080/realms/chorus'
    if response_ok && [ "$(read_response '.realm')" = chorus ]; then
        break
    fi
    if (( SECONDS >= deadline )); then
        log_red "Timed out waiting for Keycloak realm chorus."
    fi
    printf '.'
    sleep 5
done
echo
