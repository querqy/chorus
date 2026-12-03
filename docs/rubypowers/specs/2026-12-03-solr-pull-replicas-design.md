# Chorus SolrCloud PULL replica variant

Status: Approved by the user on 2026-12-03.

## Purpose

Provide a quickstart variant that demonstrates SolrCloud PULL replication on
Chorus's existing three Solr nodes, with ZooKeeper embedded in the node that
hosts the NRT leaders. This removes the separate ZooKeeper containers.

## Decisions

- User: "one NRT and two PULL." Rationale: demonstrate PULL replication with
  a single indexing node. This supersedes the intermediate NRT/TLOG/PULL
  topology.
- User: "embedded ZK on the NRT." Rationale: retain SolrCloud coordination
  without running separate ZooKeeper containers.
- User: "three Solr nodes." Rationale: use the existing solr1, solr2, and solr3
  services.
- User: "great, lets do it." Rationale: proceed with the reviewed design,
  including explicit leader placement and compatibility with vector loading.

## Proposed interface and topology

Add `./quickstart.sh --with-pull-replicas`. Keep the existing two-shard
`ecommerce` collection. The target per shard is `nrtReplicas: 1`,
`tlogReplicas: 0`, and `pullReplicas: 2`. The result is two NRT and four PULL
replicas across three Solr nodes:

- `solr1`: both shards' NRT leaders, plus embedded ZooKeeper on port 9983.
- `solr2`: one PULL replica of each shard.
- `solr3`: one PULL replica of each shard.

Create the initial NRT replicas on solr1, then add PULL replicas explicitly on
solr2 and solr3. Each shard's three replicas must occupy distinct nodes.

Use a Compose variant for this mode that excludes zoo1, zoo2, and zoo3 and
their dependency edges. Start solr1 in SolrCloud mode without an external
`ZK_HOST`, enabling its embedded ZooKeeper. Set
`SOLR_ZOOKEEPER_EMBEDDED_HOST=0.0.0.0` so the other containers can reach it.
Point solr2 and solr3 at `ZK_HOST=solr1:9983`. Do not publish port 9983 to
the host; it only needs to be reachable within the Compose network.

Update bootstrap commands, including the security.json upload, to use
solr1:9983 in this mode. Preserve ZooKeeper state alongside solr1's data for
ordinary container restarts. Align optional monitoring with the absence of
external ZooKeeper services, without promising ensemble metrics from the
embedded server.

Document the option in quickstart help, the README, and setup instructions.
The existing quickstart invocation retains its current collection topology.

## Data flow and readiness

Continue using the existing SolrCloud endpoints, authentication, configset,
ParamSets, Querqy rules, SMUI, and optional services. SolrCloud routes writes to
the shard leaders; PULL replicas fetch committed index segments. The current
sample-data loaders already issue explicit hard commits. Document that later
updates also require a hard commit to reach PULL replicas; soft commits alone
are insufficient.

Both normal and vector document loaders continue posting updates to
`http://localhost:8983/solr/ecommerce/update?commit=true`, mapped to solr1.
Port 9983 is only for ZooKeeper coordination, never for document updates.

Validate collection creation responses. Before reporting readiness in PULL
mode, use bounded polling to verify the requested replica types, active state,
one leader per shard, distinct nodes per shard, and replication of the loaded
data to every PULL replica. Query individual cores with `distrib=false` and
compare document counts with their shard leader after the final data commit.
Print useful diagnostics and exit unsuccessfully on API errors or timeout.

## Availability

This is a local development/demo topology. Embedded ZooKeeper is not supported
for production deployments. solr1 is a single point of failure for both
indexing and cluster coordination. PULL replicas cannot become leaders.
Stopping solr1 removes both NRT leaders and ZooKeeper; it does not provide
automatic indexing failover. Existing PULL replicas may serve their last
replicated data through direct core requests, subject to SolrCloud recovery
constraints, but normal cluster operation requires solr1 to return.

## Verification

Check shell syntax and help output. Verify both collection-creation payloads
and failure handling without starting the full stack. Run a Docker smoke test
when available: confirm exactly three Solr containers and no separate
ZooKeeper containers, a shared ZooKeeper endpoint at solr1:9983, two shards,
one NRT and two PULL replicas per shard, the specified placements,
authenticated querying, matching per-shard document counts, and a working
Blacklight search. In an isolated test stack, restart solr1 and verify
ZooKeeper state, collection configuration, and PULL replication recover.
Record any runtime checks that could not be completed.

## References

- [Solr collection creation parameters](https://solr.apache.org/guide/solr/10_1/deployment-guide/collection-management.html)
- [Replica types and recovery](https://solr.apache.org/guide/solr/10_1/deployment-guide/solrcloud-shards-indexing.html)
- [Commits and transaction logs](https://solr.apache.org/guide/solr/10_1/configuration-guide/commits-transaction-logs.html)
- [Embedded ZooKeeper startup](https://solr.apache.org/guide/solr/10_1/deployment-guide/solr-control-script-reference.html#solrcloud-mode)
- [Embedded ZooKeeper limitations and network binding](https://solr.apache.org/guide/solr/10_1/deployment-guide/taking-solr-to-production.html)
