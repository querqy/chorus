#!/bin/bash
set -e
deadline=$((SECONDS + ${SOLR_WAIT_TIMEOUT:-300}))
until curl --silent --show-error --fail --connect-timeout 2 --max-time 10 \
    --user solr:SolrRocks 'http://localhost:8983/solr/admin/collections?action=CLUSTERSTATUS' \
    | jq -e '.cluster.live_nodes | length == 3' >/dev/null; do
    if (( SECONDS >= deadline )); then
        echo "Timed out waiting for three live Solr nodes." >&2
        exit 1
    fi
    printf '.'
    sleep 5
done
echo
