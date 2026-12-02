/*
 * tempdb_usage_by_session.sql
 *
 * Purpose : Who is filling tempdb right now. Shows tempdb space per
 *           session (user objects such as #temp tables, and internal
 *           objects such as sorts, hashes and spools), including space
 *           held by queries that are still running, plus the query text.
 * Tested  : SQL Server 2016 - 2022
 * Changes : None. Read-only.
 * Run as  : A login with VIEW SERVER STATE
 *           (SQL Server 2022: VIEW SERVER PERFORMANCE STATE is enough).
 *
 * Note    : The old version filtered on the session's current database =
 *           'tempdb', which hides almost everyone: tempdb is used by
 *           sessions connected to any database.
 *
 * Author  : Mohamed Abouhashem
 */

SET NOCOUNT ON;

-- 1. tempdb file usage overview
SELECT
    SUM(total_page_count)              * 8 / 1024 AS total_mb,
    SUM(allocated_extent_page_count)   * 8 / 1024 AS allocated_mb,
    SUM(unallocated_extent_page_count) * 8 / 1024 AS free_mb,
    SUM(user_object_reserved_page_count)     * 8 / 1024 AS user_objects_mb,
    SUM(internal_object_reserved_page_count) * 8 / 1024 AS internal_objects_mb,
    SUM(version_store_reserved_page_count)   * 8 / 1024 AS version_store_mb
FROM tempdb.sys.dm_db_file_space_usage;

-- 2. Top sessions by tempdb space (completed tasks + running tasks)
WITH session_alloc AS (
    SELECT session_id,
           user_objects_alloc_page_count       - user_objects_dealloc_page_count     AS user_pages,
           internal_objects_alloc_page_count   - internal_objects_dealloc_page_count AS internal_pages
    FROM   sys.dm_db_session_space_usage
),
task_alloc AS (
    SELECT session_id,
           SUM(user_objects_alloc_page_count     - user_objects_dealloc_page_count)     AS user_pages,
           SUM(internal_objects_alloc_page_count - internal_objects_dealloc_page_count) AS internal_pages
    FROM   sys.dm_db_task_space_usage
    GROUP  BY session_id
)
SELECT TOP (20)
    s.session_id,
    s.login_name,
    s.host_name,
    s.program_name,
    DB_NAME(s.database_id)                                        AS current_db,
    s.status,
    (ISNULL(sa.user_pages, 0)     + ISNULL(ta.user_pages, 0))     * 8 / 1024.0 AS user_objects_mb,
    (ISNULL(sa.internal_pages, 0) + ISNULL(ta.internal_pages, 0)) * 8 / 1024.0 AS internal_objects_mb,
    r.start_time                                                  AS request_start,
    r.wait_type,
    SUBSTRING(t.text, 1, 300)                                     AS query_text
FROM   sys.dm_exec_sessions s
LEFT   JOIN session_alloc sa      ON sa.session_id = s.session_id
LEFT   JOIN task_alloc    ta      ON ta.session_id = s.session_id
LEFT   JOIN sys.dm_exec_requests r ON r.session_id = s.session_id
OUTER  APPLY sys.dm_exec_sql_text(r.sql_handle) t
WHERE  s.is_user_process = 1
AND    (ISNULL(sa.user_pages, 0) + ISNULL(ta.user_pages, 0)
      + ISNULL(sa.internal_pages, 0) + ISNULL(ta.internal_pages, 0)) > 0
ORDER  BY user_objects_mb + internal_objects_mb DESC;

-- 3. Long-running transactions holding the version store
--    (snapshot isolation / RCSI / online index builds)
SELECT TOP (10)
    at.session_id,
    at.transaction_id,
    at.elapsed_time_seconds / 60 AS elapsed_min,
    s.login_name,
    s.program_name
FROM   sys.dm_tran_active_snapshot_database_transactions at
JOIN   sys.dm_exec_sessions s ON s.session_id = at.session_id
ORDER  BY at.elapsed_time_seconds DESC;
