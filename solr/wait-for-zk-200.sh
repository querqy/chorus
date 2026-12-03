#!/bin/bash
set -e
deadline=$((SECONDS + ${SOLR_WAIT_TIMEOUT:-300}))
until curl --silent --show-error --fail --connect-timeout 2 --max-time 10 \
    --user solr:SolrRocks -o /dev/null \
    'http://localhost:8983/solr/admin/zookeeper?path=/security.json&detail=true'; do
    if (( SECONDS >= deadline )); then
        echo "Timed out waiting for Solr's ZooKeeper security configuration." >&2
        exit 1
    fi
    printf '.'
    sleep 5
done
echo
