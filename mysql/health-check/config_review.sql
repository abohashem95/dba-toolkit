/*
 * config_review.sql
 *
 * Purpose : Show the MySQL settings that most often need tuning, with the values the server is using and the status counters that tell you whether to change them.
 * Tested  : MySQL 8.0
 * Changes : None. Read-only. Suggested SET statements are comments.
 * Usage   : mysql -u <DBA_USER> -p < config_review.sql
 *           Judge the counters after the server has run a normal business cycle, not right after a restart.
 *
 * Author  : Mohamed Abouhashem
 */

-- 1. Current values of the settings reviewed below.
SELECT variable_name, variable_value
FROM   performance_schema.global_variables
WHERE  variable_name IN (
         'innodb_buffer_pool_size', 'innodb_log_file_size', 'innodb_redo_log_capacity',
         'innodb_flush_log_at_trx_commit', 'sync_binlog', 'innodb_io_capacity',
         'max_connections', 'thread_cache_size', 'skip_name_resolve',
         'wait_timeout', 'net_read_timeout', 'net_write_timeout', 'max_allowed_packet',
         'tmp_table_size', 'max_heap_table_size',
         'slow_query_log', 'long_query_time', 'binlog_expire_logs_seconds',
         'lower_case_table_names', 'datadir', 'log_error')
ORDER  BY variable_name;

-- 2. Buffer pool: misses that go to disk vs. logical read requests.
--    A miss ratio well above 1% on a busy server suggests the buffer pool is too small
--    (typical dedicated server: 50-70% of RAM; shared server: much less).
SELECT ROUND(100 * r.v / NULLIF(q.v, 0), 3) AS buffer_pool_miss_pct
FROM  (SELECT VARIABLE_VALUE + 0 AS v FROM performance_schema.global_status WHERE VARIABLE_NAME = 'Innodb_buffer_pool_reads')         AS r,
      (SELECT VARIABLE_VALUE + 0 AS v FROM performance_schema.global_status WHERE VARIABLE_NAME = 'Innodb_buffer_pool_read_requests') AS q;

-- 3. Connections: a high Threads_created / Connections ratio means thread_cache_size is too low.
--    Max_used_connections far below max_connections means you can lower max_connections (it costs memory).
SELECT VARIABLE_NAME, VARIABLE_VALUE
FROM   performance_schema.global_status
WHERE  VARIABLE_NAME IN ('Threads_created', 'Connections', 'Max_used_connections',
                         'Aborted_clients', 'Aborted_connects');

-- 4. Temporary tables: if Created_tmp_disk_tables is a large share of Created_tmp_tables, look at
--    the queries (indexes, sorts) before raising tmp_table_size / max_heap_table_size.
--    Keep those two equal: the smaller one is the effective limit.
SELECT VARIABLE_NAME, VARIABLE_VALUE
FROM   performance_schema.global_status
WHERE  VARIABLE_NAME IN ('Created_tmp_tables', 'Created_tmp_disk_tables', 'Sort_merge_passes');

-- 5. Redo log pressure: Innodb_log_waits > 0 means sessions waited for log buffer space.
SELECT VARIABLE_NAME, VARIABLE_VALUE
FROM   performance_schema.global_status
WHERE  VARIABLE_NAME IN ('Innodb_log_waits', 'Innodb_os_log_fsyncs');

-- Durability warning:
--   innodb_flush_log_at_trx_commit = 1 and sync_binlog = 1 are the safe settings.
--   Value 0 or 2 is faster but can lose about one second of committed transactions on a crash.
--   Only accept that on data you can rebuild.
--
-- Examples of dynamic changes (review, then run one at a time; persist them in my.cnf too,
-- or use SET PERSIST on 8.0, otherwise they are lost at restart):
--   SET PERSIST innodb_buffer_pool_size = <BYTES>;       -- online resize in 8.0
--   SET PERSIST max_connections         = <N>;
--   SET PERSIST wait_timeout            = <SECONDS>;
--
-- Static settings (need a restart, edit my.cnf): lower_case_table_names (initialisation only,
-- see the lower_case_table_names guide), innodb_log_file_size (before 8.0.30).
