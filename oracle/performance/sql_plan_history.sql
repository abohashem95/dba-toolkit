/*
 * sql_plan_history.sql
 *
 * Purpose : Shows every execution plan a SQL_ID has used, with per-execution cost from AWR and the cursor cache, to spot plan changes.
 * Tested  : Oracle 19c
 * Changes : None. Read-only.
 * Usage   : sqlplus / as sysdba @sql_plan_history.sql
 *           You are prompted for the SQL_ID and the number of days.
 *           In a multitenant database run it inside the PDB that owns the SQL.
 *
 * Licensing : DBA_HIST_* views and AWR plans need the Oracle Diagnostics Pack.
 *             Without it, run only sections 3 and 4 (cursor cache).
 *
 * What to look for
 *   Two or more PLAN_HASH_VALUEs with very different ela_ms_per_exec, and
 *   the snapshot where the slow one first appeared. That time usually matches
 *   a statistics gathering, an index change or a parameter change.
 *
 * Author  : Mohamed Abouhashem
 */

SET LINESIZE 200
SET PAGESIZE 200
SET LONG 100000
SET VERIFY OFF

ACCEPT sql_id CHAR PROMPT 'SQL_ID: '
ACCEPT days_back NUMBER DEFAULT 7 PROMPT 'Days of AWR history [7]: '

COLUMN begin_time FORMAT a17

PROMPT
PROMPT === 1. Summary per plan (AWR) ===
-- The *_DELTA columns hold the work done inside each snapshot. The *_TOTAL
-- columns are cumulative since the cursor was loaded and must not be summed.
SELECT s.plan_hash_value,
       MIN(sn.begin_interval_time)                                          AS first_seen,
       MAX(sn.end_interval_time)                                            AS last_seen,
       SUM(s.executions_delta)                                              AS execs,
       ROUND(SUM(s.elapsed_time_delta) / 1000 / NULLIF(SUM(s.executions_delta), 0), 2) AS ela_ms_per_exec,
       ROUND(SUM(s.cpu_time_delta)     / 1000 / NULLIF(SUM(s.executions_delta), 0), 2) AS cpu_ms_per_exec,
       ROUND(SUM(s.buffer_gets_delta)  / NULLIF(SUM(s.executions_delta), 0))           AS gets_per_exec,
       ROUND(SUM(s.disk_reads_delta)   / NULLIF(SUM(s.executions_delta), 0))           AS reads_per_exec,
       ROUND(SUM(s.rows_processed_delta) / NULLIF(SUM(s.executions_delta), 0))         AS rows_per_exec
FROM   dba_hist_sqlstat  s
JOIN   dba_hist_snapshot sn
       ON  sn.snap_id         = s.snap_id
       AND sn.dbid            = s.dbid
       AND sn.instance_number = s.instance_number
WHERE  s.sql_id = '&sql_id'
AND    sn.begin_interval_time > SYSTIMESTAMP - NUMTODSINTERVAL(&days_back, 'DAY')
GROUP  BY s.plan_hash_value
ORDER  BY ela_ms_per_exec DESC NULLS LAST;

PROMPT
PROMPT === 2. Timeline per snapshot (AWR) ===
SELECT TO_CHAR(sn.begin_interval_time, 'YYYY-MM-DD HH24:MI')                AS begin_time,
       s.instance_number                                                    AS inst,
       s.plan_hash_value,
       s.executions_delta                                                   AS execs,
       ROUND(s.elapsed_time_delta / 1000 / NULLIF(s.executions_delta, 0), 2) AS ela_ms_per_exec,
       ROUND(s.buffer_gets_delta  / NULLIF(s.executions_delta, 0))          AS gets_per_exec
FROM   dba_hist_sqlstat  s
JOIN   dba_hist_snapshot sn
       ON  sn.snap_id         = s.snap_id
       AND sn.dbid            = s.dbid
       AND sn.instance_number = s.instance_number
WHERE  s.sql_id = '&sql_id'
AND    sn.begin_interval_time > SYSTIMESTAMP - NUMTODSINTERVAL(&days_back, 'DAY')
ORDER  BY sn.begin_interval_time, s.instance_number;

PROMPT
PROMPT === 3. Child cursors currently in the shared pool ===
SELECT inst_id,
       child_number,
       plan_hash_value,
       executions,
       ROUND(elapsed_time / 1000 / NULLIF(executions, 0), 2) AS ela_ms_per_exec,
       ROUND(buffer_gets / NULLIF(executions, 0))            AS gets_per_exec,
       is_bind_sensitive,
       is_bind_aware,
       sql_plan_baseline,
       sql_profile
FROM   gv$sql
WHERE  sql_id = '&sql_id'
ORDER  BY inst_id, child_number;

PROMPT
PROMPT === 4. Plans in the cursor cache (this instance) ===
SELECT plan_table_output
FROM   TABLE(DBMS_XPLAN.DISPLAY_CURSOR(sql_id => '&sql_id',
                                       cursor_child_no => NULL,
                                       format => 'TYPICAL +PEEKED_BINDS'));

PROMPT
PROMPT === 5. Plans stored in AWR ===
SELECT plan_table_output
FROM   TABLE(DBMS_XPLAN.DISPLAY_WORKLOAD_REPOSITORY(sql_id => '&sql_id'));

/*
 * For a statement that has not run yet (writes rows to PLAN_TABLE, and shows
 * an estimate that can differ from the plan used at run time):
 *
 *   EXPLAIN PLAN FOR <YOUR_QUERY>;
 *   SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY);
 */

UNDEFINE sql_id
UNDEFINE days_back
