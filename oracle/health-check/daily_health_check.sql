/*
 * daily_health_check.sql
 *
 * Purpose : One-page morning check for an Oracle database (single
 *           instance or RAC): instances, alert log errors, Data Guard
 *           apply gap, last RMAN jobs, ASM space, FRA, tablespaces,
 *           blocking locks and failed scheduler jobs.
 * Tested  : Oracle 19c (RAC and single instance, ASM and file system)
 * Changes : None. Read-only.
 * Usage   : sqlplus / as sysdba @daily_health_check.sql
 *           Spool it to keep a daily history:
 *             SPOOL health_&_CONNECT_IDENTIFIER..txt
 *
 * Author  : Mohamed Abouhashem
 */

SET PAGESIZE 200
SET LINESIZE 220
SET FEEDBACK OFF
COLUMN instance_name FORMAT A12
COLUMN host_name     FORMAT A25
COLUMN message_text  FORMAT A120 WORD_WRAPPED
COLUMN name          FORMAT A20
COLUMN owner         FORMAT A20
COLUMN object_name   FORMAT A30
COLUMN job_name      FORMAT A40

PROMPT
PROMPT ===== 1. Database and instances =====
SELECT name, db_unique_name, open_mode, database_role, log_mode, flashback_on
FROM   v$database;

SELECT inst_id, instance_name, host_name, status, archiver,
       TO_CHAR(startup_time, 'YYYY-MM-DD HH24:MI') AS started
FROM   gv$instance
ORDER  BY inst_id;

PROMPT
PROMPT ===== 2. ORA- errors in the alert log, last 24 hours =====
SELECT inst_id,
       TO_CHAR(originating_timestamp, 'YYYY-MM-DD HH24:MI:SS') AS ts,
       message_text
FROM   gv$diag_alert_ext
WHERE  originating_timestamp > SYSTIMESTAMP - INTERVAL '1' DAY
AND    message_text LIKE '%ORA-%'
ORDER  BY originating_timestamp DESC
FETCH  FIRST 50 ROWS ONLY;

PROMPT
PROMPT ===== 3. Data Guard: archived but not applied (run on primary) =====
SELECT a.thread#,
       b.last_seq,
       a.applied_seq,
       TO_CHAR(a.last_app_timestamp, 'YYYY-MM-DD HH24:MI') AS last_applied,
       b.last_seq - a.applied_seq                          AS gap
FROM  (SELECT thread#, MAX(sequence#) applied_seq, MAX(next_time) last_app_timestamp
       FROM   v$archived_log
       WHERE  applied = 'YES' AND dest_id <> 1
       GROUP  BY thread#) a,
      (SELECT thread#, MAX(sequence#) last_seq
       FROM   v$archived_log
       GROUP  BY thread#) b
WHERE  a.thread# = b.thread#;

PROMPT
PROMPT ===== 4. RMAN jobs, last 2 days =====
SELECT input_type, status,
       TO_CHAR(start_time, 'YYYY-MM-DD HH24:MI') AS started,
       ROUND(elapsed_seconds / 60, 1)            AS minutes,
       output_bytes_display                      AS size_out
FROM   v$rman_backup_job_details
WHERE  start_time > SYSDATE - 2
ORDER  BY start_time DESC;

PROMPT
PROMPT ===== 5. ASM disk groups =====
SELECT name, state, type,
       ROUND(total_mb / 1024)        AS total_gb,
       ROUND(free_mb / 1024)         AS free_gb,
       ROUND(usable_file_mb / 1024)  AS usable_gb,
       ROUND(100 - free_mb * 100 / NULLIF(total_mb, 0), 1) AS pct_used
FROM   v$asm_diskgroup
ORDER  BY name;

PROMPT
PROMPT ===== 6. Fast Recovery Area =====
SELECT name,
       ROUND(space_limit / POWER(1024, 3), 1)       AS limit_gb,
       ROUND(space_used / POWER(1024, 3), 1)        AS used_gb,
       ROUND(space_reclaimable / POWER(1024, 3), 1) AS reclaimable_gb,
       ROUND((space_used - space_reclaimable) * 100 / NULLIF(space_limit, 0), 1) AS pct_full
FROM   v$recovery_file_dest;

PROMPT
PROMPT ===== 7. Tablespaces above 85% of their autoextend maximum =====
SELECT df.tablespace_name,
       ROUND(df.max_bytes / POWER(1024, 3), 1)                          AS max_gb,
       ROUND((df.curr_bytes - NVL(fs.free_bytes, 0)) / POWER(1024, 3), 1) AS used_gb,
       ROUND((df.curr_bytes - NVL(fs.free_bytes, 0)) * 100 / df.max_bytes, 1) AS pct_of_max
FROM  (SELECT tablespace_name,
              SUM(bytes) curr_bytes,
              SUM(DECODE(maxbytes, 0, bytes, maxbytes)) max_bytes
       FROM   dba_data_files GROUP BY tablespace_name) df
LEFT  JOIN (SELECT tablespace_name, SUM(bytes) free_bytes
            FROM dba_free_space GROUP BY tablespace_name) fs
      ON fs.tablespace_name = df.tablespace_name
WHERE (df.curr_bytes - NVL(fs.free_bytes, 0)) * 100 / df.max_bytes > 85
ORDER BY pct_of_max DESC;

PROMPT
PROMPT ===== 8. Sessions blocking others =====
SELECT s.inst_id, s.sid, s.serial#, s.username, s.machine, s.program,
       s.status, s.last_call_et AS seconds_in_state,
       (SELECT COUNT(*) FROM gv$session w
        WHERE  w.blocking_session = s.sid
        AND    w.blocking_instance = s.inst_id) AS sessions_blocked
FROM   gv$session s
WHERE  EXISTS (SELECT 1 FROM gv$session w
               WHERE  w.blocking_session = s.sid
               AND    w.blocking_instance = s.inst_id)
ORDER  BY sessions_blocked DESC;

PROMPT
PROMPT ===== 9. Scheduler jobs that failed in the last 24 hours =====
SELECT owner, job_name, status,
       TO_CHAR(actual_start_date, 'YYYY-MM-DD HH24:MI') AS started,
       error#
FROM   dba_scheduler_job_run_details
WHERE  log_date > SYSTIMESTAMP - INTERVAL '1' DAY
AND    status <> 'SUCCEEDED'
ORDER  BY log_date DESC;

SET FEEDBACK ON
PROMPT
PROMPT ===== Done =====
