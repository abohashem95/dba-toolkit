/*
 * galera_status.sql
 *
 * Purpose : Check the health of a Galera cluster node: cluster size, node state, sync status and flow control.
 * Tested  : MariaDB 10.6 with Galera 4 (variable names are the same on Percona XtraDB Cluster 8.0)
 * Changes : None. Read-only.
 * Usage   : Run in the mysql client on each node and compare. Expected on a healthy node:
 *           wsrep_ready = ON, wsrep_connected = ON, wsrep_cluster_status = Primary,
 *           wsrep_local_state_comment = Synced, wsrep_cluster_size = number of nodes.
 *
 * Author  : Mohamed Abouhashem
 */

-- 1. Node and cluster state in one result
SHOW GLOBAL STATUS
WHERE Variable_name IN (
    'wsrep_ready',                -- ON when the node accepts queries
    'wsrep_connected',            -- ON when the node is connected to the cluster
    'wsrep_cluster_status',       -- Primary = has quorum; anything else = split brain / non-primary
    'wsrep_cluster_size',         -- nodes this node can currently see
    'wsrep_local_state_comment',  -- Synced, Donor/Desynced, Joining, Joined
    'wsrep_local_state_uuid',     -- must be identical on all nodes
    'wsrep_cluster_state_uuid',
    'wsrep_local_index'           -- position of this node in the cluster
);

-- 2. Replication pressure. A queue that keeps growing means this node is applying slower
--    than the cluster writes. Flow control paused > 0.1 means writes are being throttled.
SHOW GLOBAL STATUS
WHERE Variable_name IN (
    'wsrep_local_recv_queue_avg',
    'wsrep_local_send_queue_avg',
    'wsrep_flow_control_paused',
    'wsrep_flow_control_sent',
    'wsrep_local_cert_failures',  -- conflicts: same rows changed on two nodes
    'wsrep_local_bf_aborts'
);

-- 3. Cluster settings worth knowing when a node will not join
SHOW GLOBAL VARIABLES
WHERE Variable_name IN (
    'wsrep_cluster_name',
    'wsrep_cluster_address',
    'wsrep_node_name',
    'wsrep_sst_method',
    'wsrep_on',
    'wsrep_provider_options'
);

-- 4. Binary log retention (affects how far back you can recover or catch a replica up).
--    MySQL 8.0 uses binlog_expire_logs_seconds; MariaDB 10.6 uses expire_logs_days.
SHOW GLOBAL VARIABLES LIKE '%expire_logs%';

-- 5. Cluster members as seen by this node (MariaDB 10.6+ with Galera 4)
SELECT * FROM information_schema.wsrep_membership;
