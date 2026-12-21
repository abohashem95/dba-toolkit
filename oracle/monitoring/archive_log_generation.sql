/*
 * archive_log_generation.sql
 *
 * Purpose : Show the number and size of archived redo logs generated per day over the last N days.
 * Tested  : 19c
 * Changes : None. Read-only.
 * Usage   : sqlplus / as sysdba @archive_log_generation.sql   (change the days value below)
 *
 * Author  : Mohamed Abouhashem
 */

SET LINESIZE 160 PAGESIZE 100
DEFINE days_back = 7

COLUMN arch_date FORMAT a12
COLUMN archived_logs FORMAT 999,990
COLUMN size_gb FORMAT 999,990.99

-- Compare the date column as a DATE, not as a string: converting COMPLETION_TIME
-- with TO_CHAR before filtering breaks the comparison and prevents index use.
-- DEST_ID = 1 counts each log once (local destination) when several destinations exist.
-- RAC: the view holds all threads, so the totals cover the whole cluster.
SELECT TRUNC(completion_time)                   AS arch_date,
       COUNT(*)                                 AS archived_logs,
       ROUND(SUM(blocks * block_size) / POWER(1024, 3), 2) AS size_gb
FROM   v$archived_log
WHERE  completion_time >= TRUNC(SYSDATE) - &days_back
AND    dest_id = 1
GROUP  BY TRUNC(completion_time)
ORDER  BY arch_date;