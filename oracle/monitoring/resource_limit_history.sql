/*
 * resource_limit_history.sql
 *
 * Purpose : Shows the history of instance resource usage (sessions, processes, ...) against its limit from AWR snapshots.
 * Tested  : Oracle 19c
 * Changes : None. Read-only.
 * Usage   : sqlplus / as sysdba @resource_limit_history.sql   (edit the DEFINE lines first)
 *
 * Author  : Mohamed Abouhashem
 *
 * Note    : Reads DBA_HIST_* views (Oracle Diagnostics Pack license).
 *           Useful to decide whether SESSIONS / PROCESSES needs to be raised
 *           before ORA-00018 / ORA-00020 appear.
 */

DEFINE v_resource = 'sessions'
DEFINE v_days     = 7

SET LINESIZE 200 PAGESIZE 100 VERIFY OFF
COL snapshot_time  FOR A20
COL resource_name  FOR A20

PROMPT == Usage of &v_resource per AWR snapshot, last &v_days days
SELECT s.snap_id,
       s.instance_number,
       TO_CHAR(s.end_interval_time, 'YYYY-MM-DD HH24:MI') AS snapshot_time,
       r.resource_name,
       r.current_utilization,
       r.max_utilization,
       r.limit_value,
       -- limit_value is text and can be 'UNLIMITED'; guard the percentage
       CASE WHEN REGEXP_LIKE(TRIM(r.limit_value), '^[0-9]+$')
            THEN ROUND(100 * r.max_utilization / TO_NUMBER(TRIM(r.limit_value)), 1)
       END AS max_pct_of_limit
FROM   dba_hist_snapshot       s
JOIN   dba_hist_resource_limit r ON  r.snap_id         = s.snap_id
                                 AND r.dbid            = s.dbid
                                 AND r.instance_number = s.instance_number
WHERE  r.resource_name = LOWER('&v_resource')
AND    s.end_interval_time >= SYSTIMESTAMP - &v_days
-- Chronological order. The old note sorted by the formatted text column,
-- which does not order correctly across months.
ORDER  BY s.instance_number, s.snap_id;

PROMPT
PROMPT == Peak per instance in the same period
SELECT s.instance_number,
       r.resource_name,
       MAX(r.max_utilization) AS peak_utilization,
       MAX(r.limit_value)     AS limit_value
FROM   dba_hist_snapshot       s
JOIN   dba_hist_resource_limit r ON  r.snap_id         = s.snap_id
                                 AND r.dbid            = s.dbid
                                 AND r.instance_number = s.instance_number
WHERE  r.resource_name = LOWER('&v_resource')
AND    s.end_interval_time >= SYSTIMESTAMP - &v_days
GROUP  BY s.instance_number, r.resource_name
ORDER  BY s.instance_number;
