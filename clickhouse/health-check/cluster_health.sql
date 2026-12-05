/*
 * cluster_health.sql
 *
 * Purpose : Check ClickHouse cluster topology, replica state, replication queue, distributed DDL and long running queries.
 * Tested  : Written for ClickHouse 23.x and later; confirm column names on your version.
 * Changes : None. Read-only.
 * Usage   : clickhouse-client --host <CH_HOST> --user <CH_USER> --ask-password --multiquery < cluster_health.sql
 *           Replace <CLUSTER_NAME> before running (the first query lists the names).
 *
 * Author  : Mohamed Abouhashem
 */

-- 1. Topology: shards, replicas and connection errors seen by this node.
SELECT cluster, shard_num, replica_num, host_name, port, is_local, errors_count
FROM system.clusters
ORDER BY cluster, shard_num, replica_num;

-- 2. Unhealthy replicas only. An empty result is the good result.
--    system.replicas is local, so clusterAllReplicas() asks every node.
--    The thresholds are starting points; tune them to your ingest rate.
SELECT
    hostName() AS node,
    database,
    table,
    is_readonly,
    is_session_expired,
    active_replicas,
    total_replicas,
    queue_size,
    absolute_delay
FROM clusterAllReplicas('<CLUSTER_NAME>', system.replicas)
WHERE is_readonly
   OR is_session_expired
   OR active_replicas < total_replicas
   OR queue_size > 20
   OR absolute_delay > 300
ORDER BY absolute_delay DESC, queue_size DESC;

-- 3. Replication queue entries that keep retrying or being postponed, with the reason.
SELECT
    hostName() AS node,
    database,
    table,
    type,
    create_time,
    num_tries,
    num_postponed,
    postpone_reason,
    last_exception
FROM clusterAllReplicas('<CLUSTER_NAME>', system.replication_queue)
WHERE num_tries > 1 OR num_postponed > 100
ORDER BY create_time
LIMIT 50;

-- 4. ON CLUSTER statements that failed or have not finished on every host.
SELECT entry, host, status, query_create_time, exception_code, exception_text, query
FROM system.distributed_ddl_queue
WHERE cluster = '<CLUSTER_NAME>'
  AND (status != 'Finished' OR exception_code != 0)
ORDER BY query_create_time DESC
LIMIT 50;

-- 5. Running queries across the cluster, longest first.
--    is_initial_query = 1 hides the per-shard sub-queries of distributed queries.
SELECT
    hostName() AS node,
    query_id,
    user,
    round(elapsed, 1) AS elapsed_s,
    read_rows,
    formatReadableSize(memory_usage) AS memory,
    substring(query, 1, 200) AS query_start
FROM clusterAllReplicas('<CLUSTER_NAME>', system.processes)
WHERE is_initial_query
ORDER BY elapsed DESC
LIMIT 20;

-- To stop one runaway query (check query_id and user first):
-- KILL QUERY ON CLUSTER '<CLUSTER_NAME>' WHERE query_id = '<QUERY_ID>';
