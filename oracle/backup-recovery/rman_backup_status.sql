/*
 * rman_backup_status.sql
 *
 * Purpose : Recent RMAN jobs, split into database backups and archivelog
 *           backups, with status, duration and output size.
 *           Use it every morning to confirm last night's backups ran.
 * Tested  : Oracle 12c, 19c
 * Changes : None. Read-only.
 * Usage   : sqlplus / as sysdba @rman_backup_status.sql
 *           Change DAYS_BACK below to look further back.
 *
 * What to look for
 *   STATUS other than COMPLETED (FAILED, COMPLETED WITH ERRORS, RUNNING
 *   for too long), and gaps where an expected nightly job is missing.
 *
 * Author  : Mohamed Abouhashem
 */

SET LINESIZE 220
SET PAGESIZE 200
COLUMN backup_type   FORMAT A14
COLUMN status        FORMAT A24
COLUMN start_time    FORMAT A19
COLUMN end_time      FORMAT A19
COLUMN backup_size   FORMAT A12
COLUMN output_device FORMAT A12
DEFINE DAYS_BACK = 10

PROMPT
PROMPT === Database / datafile / controlfile backups (last &DAYS_BACK days) ===
SELECT input_type                                       AS backup_type,
       status,
       TO_CHAR(start_time, 'YYYY-MM-DD HH24:MI:SS')     AS start_time,
       TO_CHAR(end_time,   'YYYY-MM-DD HH24:MI:SS')     AS end_time,
       ROUND(elapsed_seconds / 60, 1)                   AS elapsed_min,
       output_bytes_display                             AS backup_size,
       ROUND(compression_ratio, 2)                      AS compress_ratio,
       output_device_type                               AS output_device
FROM   v$rman_backup_job_details
WHERE  start_time > SYSDATE - &DAYS_BACK
AND    input_type <> 'ARCHIVELOG'
ORDER  BY start_time DESC;

PROMPT
PROMPT === Archivelog backups (last &DAYS_BACK days) ===
SELECT input_type                                       AS backup_type,
       status,
       TO_CHAR(start_time, 'YYYY-MM-DD HH24:MI:SS')     AS start_time,
       TO_CHAR(end_time,   'YYYY-MM-DD HH24:MI:SS')     AS end_time,
       ROUND(elapsed_seconds / 60, 1)                   AS elapsed_min,
       output_bytes_display                             AS backup_size,
       output_device_type                               AS output_device
FROM   v$rman_backup_job_details
WHERE  start_time > SYSDATE - &DAYS_BACK
AND    input_type = 'ARCHIVELOG'
ORDER  BY start_time DESC;

PROMPT
PROMPT === Jobs that did not complete cleanly ===
SELECT input_type, status,
       TO_CHAR(start_time, 'YYYY-MM-DD HH24:MI:SS') AS start_time
FROM   v$rman_backup_job_details
WHERE  start_time > SYSDATE - &DAYS_BACK
AND    status NOT IN ('COMPLETED', 'RUNNING')
ORDER  BY start_time DESC;

UNDEFINE DAYS_BACK
