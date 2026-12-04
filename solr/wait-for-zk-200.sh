#!/bin/bash
source "$(dirname "$0")/../helpers.sh"
set -e
export CURL_TIMEOUT=10

function solr_security_ready() {
    exe \
    curl --user solr:SolrRocks 'http://localhost:8983/solr/admin/zookeeper?path=/security.json&detail=true'
    response_ok
}

wait_until "${SOLR_WAIT_TIMEOUT:-300}" "Timed out waiting for Solr's ZooKeeper security configuration." solr_security_ready
