/*
 * log_switch_frequency.sql
 *
 * Purpose : Redo log switches per day and per hour, per RAC instance.
 *           Too many switches (rule of thumb: more than 4-6 per hour at
 *           peak) means the online redo logs are too small. That hurts
 *           performance (checkpoint waits) and floods the archive area.
 * Tested  : Oracle 12c, 19c, single instance and RAC
 * Changes : None. Read-only.
 * Usage   : sqlplus / as sysdba @log_switch_frequency.sql
 *
 * Author  : Mohamed Abouhashem
 */

SET PAGESIZE 999
SET LINESIZE 260

PROMPT
PROMPT === Switches per day, last 30 days ===
SELECT TRUNC(first_time)              AS switch_date,
       TO_CHAR(first_time, 'Dy')      AS day,
       thread#                        AS thread,
       COUNT(*)                       AS switches,
       ROUND(COUNT(*) / 24, 1)        AS avg_per_hour
FROM   v$log_history
WHERE  first_time > TRUNC(SYSDATE) - 30
GROUP  BY TRUNC(first_time), TO_CHAR(first_time, 'Dy'), thread#
ORDER  BY switch_date DESC, thread#;

PROMPT
PROMPT === Hourly heat map, last 7 days (one row per day and thread) ===
COLUMN day FORMAT A4
COLUMN h00 FORMAT 999
COLUMN h01 FORMAT 999
COLUMN h02 FORMAT 999
COLUMN h03 FORMAT 999
COLUMN h04 FORMAT 999
COLUMN h05 FORMAT 999
COLUMN h06 FORMAT 999
COLUMN h07 FORMAT 999
COLUMN h08 FORMAT 999
COLUMN h09 FORMAT 999
COLUMN h10 FORMAT 999
COLUMN h11 FORMAT 999
COLUMN h12 FORMAT 999
COLUMN h13 FORMAT 999
COLUMN h14 FORMAT 999
COLUMN h15 FORMAT 999
COLUMN h16 FORMAT 999
COLUMN h17 FORMAT 999
COLUMN h18 FORMAT 999
COLUMN h19 FORMAT 999
COLUMN h20 FORMAT 999
COLUMN h21 FORMAT 999
COLUMN h22 FORMAT 999
COLUMN h23 FORMAT 999
SELECT *
FROM (
    SELECT TRUNC(first_time)              AS switch_date,
           TO_CHAR(first_time, 'Dy')      AS day,
           thread#                        AS thread,
           TO_CHAR(first_time, 'HH24')    AS hh
    FROM   v$log_history
    WHERE  first_time > TRUNC(SYSDATE) - 7
)
PIVOT (
    COUNT(*) FOR hh IN (
        '00' AS h00, '01' AS h01, '02' AS h02, '03' AS h03, '04' AS h04, '05' AS h05,
        '06' AS h06, '07' AS h07, '08' AS h08, '09' AS h09, '10' AS h10, '11' AS h11,
        '12' AS h12, '13' AS h13, '14' AS h14, '15' AS h15, '16' AS h16, '17' AS h17,
        '18' AS h18, '19' AS h19, '20' AS h20, '21' AS h21, '22' AS h22, '23' AS h23
    )
)
ORDER BY switch_date DESC, thread;

PROMPT
PROMPT === Current online redo log size per thread ===
SELECT thread#, group#, ROUND(bytes / 1024 / 1024) AS size_mb, members, status
FROM   v$log
ORDER  BY thread#, group#;
