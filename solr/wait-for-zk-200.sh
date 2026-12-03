#!/bin/bash
source "$(dirname "$0")/../helpers.sh"
set -e
export CURL_TIMEOUT=10
deadline=$((SECONDS + ${SOLR_WAIT_TIMEOUT:-300}))
while true; do
    exe >/dev/null \
    curl --user solr:SolrRocks 'http://localhost:8983/solr/admin/zookeeper?path=/security.json&detail=true'
    if response_ok; then
        break
    fi
    if (( SECONDS >= deadline )); then
        log_red "Timed out waiting for Solr's ZooKeeper security configuration."
    fi
    printf '.'
    sleep 5
done
echo
