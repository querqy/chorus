#!/bin/bash
source "$(dirname "$0")/../helpers.sh"
set -e
export CURL_TIMEOUT=10

function solr_nodes_live() {
    exe \
    curl --user solr:SolrRocks 'http://localhost:8983/solr/admin/collections?action=CLUSTERSTATUS'
    [ "$(read_response '.cluster.live_nodes | length')" = 3 ]
}

wait_until "${SOLR_WAIT_TIMEOUT:-300}" "Timed out waiting for three live Solr nodes." solr_nodes_live
