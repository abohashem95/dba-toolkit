/*
 * ag_health.sql
 *
 * Purpose : Always On Availability Group health in one place:
 *           1. replica roles and connection state
 *           2. per-database sync state, send/redo queues and estimated lag
 *           3. automatic seeding progress (when adding a database or replica)
 * Tested  : SQL Server 2016 - 2022, Enterprise and Standard (Basic AG)
 * Changes : None. Read-only.
 * Run on  : The primary replica to see every replica.
 *           On a secondary you only see that secondary's rows.
 *
 * What to look for
 *   synchronization_health_desc not HEALTHY, synchronous replicas not
 *   SYNCHRONIZED, and growing log_send_queue_mb / redo_queue_mb.
 *
 * Author  : Mohamed Abouhashem
 */

SET NOCOUNT ON;

-- 1. Replicas
SELECT ag.name                              AS ag_name,
       ar.replica_server_name,
       ars.role_desc,
       ar.availability_mode_desc,
       ar.failover_mode_desc,
       ars.connected_state_desc,
       ars.synchronization_health_desc,
       ar.secondary_role_allow_connections_desc AS readable_secondary
FROM   sys.availability_groups ag
JOIN   sys.availability_replicas ar         ON ar.group_id   = ag.group_id
JOIN   sys.dm_hadr_availability_replica_states ars ON ars.replica_id = ar.replica_id
ORDER  BY ag.name, ars.role_desc, ar.replica_server_name;

-- 2. Databases: sync state and queues
SELECT ag.name                                   AS ag_name,
       ar.replica_server_name,
       DB_NAME(drs.database_id)                  AS database_name,
       drs.is_primary_replica,
       drs.synchronization_state_desc,
       drs.synchronization_health_desc,
       drs.is_suspended,
       drs.suspend_reason_desc,
       CAST(drs.log_send_queue_size / 1024.0 AS DECIMAL(12,1)) AS log_send_queue_mb,
       CAST(drs.log_send_rate       / 1024.0 AS DECIMAL(12,1)) AS send_rate_mb_s,
       CAST(drs.redo_queue_size     / 1024.0 AS DECIMAL(12,1)) AS redo_queue_mb,
       CAST(drs.redo_rate           / 1024.0 AS DECIMAL(12,1)) AS redo_rate_mb_s,
       CASE WHEN drs.redo_rate > 0
            THEN drs.redo_queue_size / drs.redo_rate END       AS est_redo_seconds,
       drs.last_commit_time
       -- On SQL Server 2019+ you can also add: drs.secondary_lag_seconds
FROM   sys.dm_hadr_database_replica_states drs
JOIN   sys.availability_replicas ar ON ar.replica_id = drs.replica_id
JOIN   sys.availability_groups   ag ON ag.group_id   = drs.group_id
ORDER  BY ag.name, database_name, drs.is_primary_replica DESC, ar.replica_server_name;

-- 3. Automatic seeding progress (empty when nothing is seeding)
SELECT local_database_name,
       role_desc,
       internal_state_desc,
       CAST(transferred_size_bytes * 100.0 / NULLIF(database_size_bytes, 0) AS DECIMAL(5,1)) AS pct_complete,
       transferred_size_bytes / 1048576  AS transferred_mb,
       database_size_bytes    / 1048576  AS database_mb,
       transfer_rate_bytes_per_second / 1048576 AS rate_mb_s,
       start_time_utc,
       estimate_time_complete_utc,
       failure_message
FROM   sys.dm_hadr_physical_seeding_stats
ORDER  BY start_time_utc DESC;
