#!/bin/bash
source "$(dirname "$0")/../helpers.sh"
set -e
export CURL_TIMEOUT=10

function keycloak_realm_ready() {
    exe \
    curl 'http://keycloak:9080/realms/chorus'
    [ "$(read_response '.realm')" = chorus ]
}

wait_until "${KEYCLOAK_WAIT_TIMEOUT:-300}" "Timed out waiting for Keycloak realm chorus." keycloak_realm_ready
