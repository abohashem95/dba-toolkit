/*
 * apply_lag_check.sql
 *
 * Purpose : Shows Data Guard transport and apply lag, the last log received and applied per thread, and any archive gap.
 * Tested  : 19c (physical standby, single instance and RAC)
 * Changes : None. Read-only.
 * Usage   : sqlplus / as sysdba @apply_lag_check.sql   (run on the standby)
 *
 * Author  : Mohamed Abouhashem
 */

SET LINESIZE 200 PAGESIZE 100

COLUMN database_role  FORMAT A18
COLUMN open_mode      FORMAT A22
COLUMN name           FORMAT A26
COLUMN value          FORMAT A16
COLUMN time_computed  FORMAT A22
COLUMN datum_time     FORMAT A22
COLUMN role           FORMAT A26
COLUMN action         FORMAT A16

PROMPT === Database role
SELECT database_role, open_mode
FROM   v$database;

-- DATUM_TIME is when the standby last heard from the primary. If it is old,
-- the lag values are stale and the real gap may be much bigger.
PROMPT === Lag as reported by Data Guard (+days hh:mm:ss)
SELECT name, value, time_computed, datum_time
FROM   v$dataguard_stats
WHERE  name IN ('transport lag', 'apply lag', 'apply finish time');

-- Filtering on the current RESETLOGS_CHANGE# keeps sequences from an earlier
-- incarnation (after a failover or flashback) out of the result.
-- With real-time apply the current log is applied from the standby redo log,
-- so a difference of 0 or 1 here is normal.
PROMPT === Last archived log received and applied, per thread
SELECT al.thread#,
       MAX(al.sequence#)                                           AS last_received,
       MAX(CASE WHEN al.applied IN ('YES', 'IN-MEMORY')
                THEN al.sequence# END)                             AS last_applied,
       MAX(al.sequence#)
         - MAX(CASE WHEN al.applied IN ('YES', 'IN-MEMORY')
                    THEN al.sequence# END)                         AS logs_behind
FROM   v$archived_log al
       JOIN v$database d
         ON al.resetlogs_change# = d.resetlogs_change#
GROUP  BY al.thread#
ORDER  BY al.thread#;

PROMPT === Archive gap (no rows = no gap)
SELECT thread#, low_sequence#, high_sequence#
FROM   v$archive_gap;

-- No recovery rows here means redo apply (MRP) is not running.
-- V$DATAGUARD_PROCESS replaces the deprecated V$MANAGED_STANDBY.
PROMPT === Data Guard processes
SELECT name, role, action, thread#, sequence#, block#
FROM   v$dataguard_process
ORDER  BY role, name;
