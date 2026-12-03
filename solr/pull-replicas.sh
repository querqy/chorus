#!/bin/bash

# Sourced by quickstart.sh after helpers.sh. HTTP URLs refer to published ports;
# node names refer to the Docker network and are fixed by the Compose overlay.

function pull_solr_request() {
    local response
    if ! response=$(curl --silent --show-error --fail-with-body --connect-timeout 5 \
        --max-time "${SOLR_REQUEST_TIMEOUT:-60}" \
        --user "${SOLR_USER:-solr}:${SOLR_PASSWORD:-SolrRocks}" "$@"); then
        printf '%s\n' "$response" >&2
        log_red "Solr HTTP request failed." >&2
    fi
    check_solr_response "$response" "Solr request" >&2
    printf '%s\n' "$response"
}

function create_pull_collection() {
    local solr_url=${SOLR_URL:-http://localhost:8983}
    local shard node response
    response=$(pull_solr_request "$solr_url/api/collections" -X POST \
        -H 'Content-Type: application/json' -d '{
          "name": "ecommerce", "config": "ecommerce", "numShards": 2,
          "nrtReplicas": 1, "tlogReplicas": 0, "pullReplicas": 0,
          "nodeSet": ["solr1:8983_solr"], "waitForFinalState": true
        }') || return 1
    for shard in shard1 shard2; do
        for node in solr2 solr3; do
            log_minor "Adding ecommerce/$shard PULL replica on $node"
            response=$(pull_solr_request \
                "$solr_url/api/collections/ecommerce/shards/$shard/replicas" -X POST \
                -H 'Content-Type: application/json' \
                -d "{\"type\":\"PULL\",\"node\":\"$node:8983_solr\",\"waitForFinalState\":true}") || return 1
        done
    done
}

function wait_for_pull_replicas() {
    local solr_url=${SOLR_URL:-http://localhost:8983}
    local deadline=$((SECONDS + ${SOLR_WAIT_TIMEOUT:-300}))
    local status shard core node url response count leader_count ready
    while true; do
        status=$(pull_solr_request \
            "$solr_url/solr/admin/collections?action=CLUSTERSTATUS&collection=ecommerce") || return 1
        ready=false
        if jq -e '
          def leader: .leader == true or .leader == "true";
          (.cluster.live_nodes | sort) ==
            ["solr1:8983_solr", "solr2:8983_solr", "solr3:8983_solr"] and
          (.cluster.collections.ecommerce.shards | keys == ["shard1", "shard2"] and
            all(.[]; .state == "active" and
              (.replicas | [.[]] | length == 3 and
                all(.[]; .state == "active") and
                ([.[] | select(leader)] | length == 1) and
                ([.[] | select(.type == "NRT" and .node_name == "solr1:8983_solr" and leader)] | length == 1) and
                ([.[] | select(.type == "PULL")] | length == 2) and
                ([.[] | select(.type == "PULL") | .node_name] | sort) ==
                  ["solr2:8983_solr", "solr3:8983_solr"])))
        ' >/dev/null <<< "$status"; then
            ready=true
            # Compare each follower with its own shard leader, never a
            # distributed collection query that could hide replication lag.
            for shard in shard1 shard2; do
                leader_count=
                while IFS=$'\t' read -r node core; do
                    case "$node" in
                        solr1:8983_solr) url=$solr_url ;;
                        solr2:8983_solr) url=${SOLR2_URL:-http://localhost:8984} ;;
                        solr3:8983_solr) url=${SOLR3_URL:-http://localhost:8985} ;;
                    esac
                    response=$(pull_solr_request \
                        "$url/solr/$core/select?q=*:*&rows=0&distrib=false") || return 1
                    count=$(jq -er '.response.numFound | select(type == "number")' <<< "$response") || return 1
                    if [ -z "$leader_count" ]; then
                        leader_count=$count
                    elif [ "$count" != "$leader_count" ]; then
                        log_minor "$shard on $node has $count documents; leader has $leader_count"
                        ready=false
                    fi
                done < <(jq -r --arg shard "$shard" '
                    .cluster.collections.ecommerce.shards[$shard].replicas |
                    [.[]] | sort_by(.node_name) | .[] | [.node_name, .core] | @tsv
                ' <<< "$status")
            done
        fi
        if $ready; then
            log_green "Both NRT leaders are on solr1 and all four PULL replicas are active and caught up."
            return 0
        fi
        if (( SECONDS >= deadline )); then
            printf '%s\n' "$status" | jq . >&2
            log_red "Timed out waiting for ecommerce NRT/PULL placement and replication."
        fi
        sleep 5
    done
}
