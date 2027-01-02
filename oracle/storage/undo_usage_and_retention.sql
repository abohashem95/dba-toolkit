/*
 * undo_usage_and_retention.sql
 *
 * Purpose : Shows undo tablespace usage, retention against the longest query, a size estimate and recent ORA-01555 errors.
 * Tested  : Written for 19c, single instance and RAC (run on a test system first)
 * Changes : None. Read-only. The ALTER statements at the end are commented out.
 * Usage   : sqlplus / as sysdba @undo_usage_and_retention.sql   (with local undo, run it inside the PDB)
 *
 * How to read it
 *   - ACTIVE extents belong to open transactions. UNEXPIRED ones are kept for
 *     read consistency and can be reused under space pressure. EXPIRED ones are
 *     free to reuse, so a tablespace that looks full is often healthy.
 *   - UNDO_RETENTION is a minimum for autoextending undo tablespaces. For a
 *     fixed-size one Oracle ignores it and tunes retention from the size, so
 *     the fix there is more space, not a higher parameter.
 *   - GV$UNDOSTAT keeps about 4 days in 10-minute rows. Older data is in
 *     DBA_HIST_UNDOSTAT, which needs the Diagnostics Pack license.
 *
 * Author  : Mohamed Abouhashem
 */

SET LINESIZE 200 PAGESIZE 200
COLUMN tablespace_name FORMAT A30
COLUMN parameter       FORMAT A20
COLUMN value           FORMAT A30
COLUMN autoextend      FORMAT A10
COLUMN begin_time      FORMAT A16

PROMPT === Undo parameters per instance
SELECT inst_id, name AS parameter, value
FROM   gv$parameter
WHERE  name IN ('undo_management', 'undo_tablespace', 'undo_retention')
ORDER  BY inst_id, name;

PROMPT === Undo tablespaces: size and growth limit
SELECT t.tablespace_name,
       t.retention,
       MAX(f.autoextensible)                                    AS autoextend,
       ROUND(SUM(f.bytes) / POWER(1024, 3), 2)                  AS size_gb,
       ROUND(SUM(GREATEST(f.bytes, f.maxbytes)) / POWER(1024, 3), 2) AS max_gb
FROM   dba_tablespaces t
       JOIN dba_data_files f ON f.tablespace_name = t.tablespace_name
WHERE  t.contents = 'UNDO'
GROUP  BY t.tablespace_name, t.retention
ORDER  BY t.tablespace_name;

PROMPT === Undo extents by status
SELECT tablespace_name,
       status,
       COUNT(*)                                AS extents,
       ROUND(SUM(bytes) / POWER(1024, 3), 2)   AS used_gb
FROM   dba_undo_extents
GROUP  BY tablespace_name, status
ORDER  BY tablespace_name, status;

PROMPT === Retention, longest query and size estimate
-- EST_PEAK_GB assumes the busiest 10 minutes last for the whole retention
-- period, so it is a safe upper figure. EST_AVG_GB uses the average rate.
-- Undo tablespaces always use the database default block size.
WITH stats AS (
    SELECT inst_id,
           MAX(maxquerylen)                                            AS longest_query_s,
           MIN(tuned_undoretention)                                    AS min_tuned_s,
           SUM(ssolderrcnt)                                            AS ora_01555,
           SUM(nospaceerrcnt)                                          AS no_space_errors,
           MAX(undoblks / NULLIF((end_time - begin_time) * 86400, 0))  AS peak_blocks_s,
           SUM(undoblks) / NULLIF(SUM((end_time - begin_time) * 86400), 0) AS avg_blocks_s
    FROM   gv$undostat
    GROUP  BY inst_id
),
params AS (
    SELECT inst_id,
           MAX(CASE name WHEN 'undo_retention' THEN TO_NUMBER(value) END) AS retention_s,
           MAX(CASE name WHEN 'db_block_size'  THEN TO_NUMBER(value) END) AS block_size
    FROM   gv$parameter
    WHERE  name IN ('undo_retention', 'db_block_size')
    GROUP  BY inst_id
)
SELECT s.inst_id,
       p.retention_s,
       s.min_tuned_s,
       s.longest_query_s,
       s.ora_01555,
       s.no_space_errors,
       ROUND(GREATEST(p.retention_s, s.longest_query_s) * s.avg_blocks_s
             * p.block_size / POWER(1024, 3), 2)  AS est_avg_gb,
       ROUND(GREATEST(p.retention_s, s.longest_query_s) * s.peak_blocks_s
             * p.block_size / POWER(1024, 3), 2)  AS est_peak_gb
FROM   stats s
       JOIN params p ON p.inst_id = s.inst_id
ORDER  BY s.inst_id;

PROMPT === Intervals with ORA-01555 or undo space errors
-- MAXQUERYID is the longest query of the interval. It is a good first suspect,
-- not proof. The alert log names the statement that failed with ORA-01555.
SELECT inst_id,
       TO_CHAR(begin_time, 'YYYY-MM-DD HH24:MI')  AS begin_time,
       ssolderrcnt                                AS ora_01555,
       nospaceerrcnt                              AS no_space_errors,
       maxquerylen                                AS longest_query_s,
       maxqueryid                                 AS longest_sql_id,
       tuned_undoretention                        AS tuned_s
FROM   gv$undostat
WHERE  ssolderrcnt > 0
OR     nospaceerrcnt > 0
ORDER  BY begin_time DESC, inst_id;

-- Possible fixes. Tune the long query first if you can: it is usually cheaper
-- than keeping hours of undo. Check disk space before allowing more growth.
-- ALTER SYSTEM SET undo_retention = <SECONDS> SCOPE = BOTH SID = '*';
-- ALTER DATABASE DATAFILE '<UNDO_DATAFILE>' AUTOEXTEND ON NEXT 512M MAXSIZE <MAX_SIZE>;
