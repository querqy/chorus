# Solr PULL Replicas Implementation Plan

> Execute inline in this session, with tests before behavior changes and a final independent code review.

**Goal:** Add an optional quickstart topology with embedded ZooKeeper and one NRT plus two PULL replicas per shard.

**Architecture:** A Compose overlay removes external ZooKeeper dependencies and runs the embedded server in solr1. Bootstrap creates both NRT leaders on solr1 and adds PULL replicas on solr2 and solr3. A bounded readiness check verifies placement and locally searchable document counts.

**Tech Stack:** Bash, jq, Docker Compose, Solr 10.1 HTTP APIs, Python standard-library tests.

### Task 1: Compose topology

- [ ] Write `tests/test_pull_replicas.py` checks against `docker compose -f docker-compose.yml -f docker-compose.pull.yml config --format json` for three enabled Solr services, no enabled zoo services, internal embedded endpoint, no published ZooKeeper port, and removed ZooKeeper dependencies.
- [ ] Run `python3 -m unittest discover -s tests -v`; expect the missing overlay to fail.
- [ ] Create `docker-compose.pull.yml`: clear solr1's `ZK_HOST`, set `SOLR_ZOOKEEPER_EMBEDDED_HOST=0.0.0.0`, set other Solr nodes' `ZK_HOST=solr1:9983`, replace dependencies using `!override`, and put the external ZooKeeper services behind an inactive profile. Set fixed Solr advertised names and an alternate Prometheus configuration without external ZooKeeper targets.
- [ ] Validate both default and overlay Compose configurations and rerun the tests.

### Task 2: Bootstrap and readiness

- [ ] Add behavioral tests using a fake Solr endpoint for valid topology, wrong types/placement, inactive replicas, replication lag, and API errors. Verify the tests fail before implementing.
- [ ] Create `solr/pull-replicas.sh`, sourced by quickstart, with collection creation and readiness functions. Create with `{"name":"ecommerce","config":"ecommerce","numShards":2,"nrtReplicas":1,"tlogReplicas":0,"pullReplicas":0,"nodeSet":["solr1:8983_solr"],"waitForFinalState":true}`; add `{"type":"PULL","node":"solr2:8983_solr","waitForFinalState":true}` and the corresponding solr3 replica for each shard using the shard replicas API.
- [ ] Poll CLUSTERSTATUS with a finite timeout. Require two active shards, three live nodes, one NRT leader on solr1 and two PULL replicas on solr2/solr3 for each shard. Query each core on its known published node port with `distrib=false` and compare `numFound` with the leader's count. Fail with diagnostics on errors or expiry.
- [ ] Add `--with-pull-replicas` to `quickstart.sh` and `helpers.sh`. Select Compose files consistently for every Compose action, use `solr1:9983` for the security upload in PULL mode, call bootstrap before loading either dataset, and check replication after setup. Keep the current default collection request with its existing replication factor, but check its response.
- [ ] Add finite timeouts and HTTP connection timeouts to the existing cluster/security wait scripts so startup failures do not hang indefinitely.
- [ ] Rerun the behavioral tests and `bash -n` on all changed shell files. Check `./quickstart.sh --help` includes the new option without invoking Docker.

### Task 3: Documentation and integration verification

- [ ] Update `README.md` and `katas/000_setting_up_chorus.md` with `./quickstart.sh --with-pull-replicas` and `./quickstart.sh --with-pull-replicas --with-vector-search`, topology, hard-commit behavior, embedded ZooKeeper limitations, restart behavior, and matching shutdown invocation.
- [ ] Run `git diff --check`, the full new test suite, and Compose validation for both modes.
- [ ] If Docker is available, build an isolated smoke stack, create an ecommerce configset, bootstrap replicas, commit representative documents with vector data, verify per-core equality and authenticated search, and restart solr1 to verify ZooKeeper/collection recovery. Avoid the quickstart's destructive teardown of any existing user stack.
- [ ] Request an independent code review, resolve substantive findings, and report exact verification and any unavailable runtime checks.
