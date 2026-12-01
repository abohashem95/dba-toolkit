/*
 * tablespace_usage.sql
 *
 * Purpose : Space usage for every permanent and temporary tablespace,
 *           including how close each one is to its autoextend maximum.
 * Tested  : Oracle 12c, 19c (single instance and RAC, CDB or PDB)
 * Changes : None. Read-only.
 * Run as  : A user with SELECT on DBA_DATA_FILES, DBA_FREE_SPACE,
 *           DBA_TEMP_FILES and V$TEMP_SPACE_HEADER (e.g. SYSTEM or a DBA role).
 *
 * Columns
 *   max_pct_used : used space as % of the autoextend maximum. This is the
 *                  number to alert on; ts_pct_used can be high and still safe
 *                  if the files can grow.
 *
 * Author  : Mohamed Abouhashem
 */

SET PAGESIZE 999
SET LINESIZE 200
COLUMN tablespace_name FORMAT A30

WITH perm AS (
    SELECT df.tablespace_name,
           MAX(df.autoextensible)                                   AS auto_ext,
           SUM(df.bytes)                                            AS curr_bytes,
           SUM(DECODE(df.maxbytes, 0, df.bytes, df.maxbytes))       AS max_bytes
    FROM   dba_data_files df
    GROUP  BY df.tablespace_name
),
perm_free AS (
    SELECT tablespace_name, SUM(bytes) AS free_bytes
    FROM   dba_free_space
    GROUP  BY tablespace_name
),
temp AS (
    SELECT tf.tablespace_name,
           MAX(tf.autoextensible)                                   AS auto_ext,
           SUM(tf.bytes)                                            AS curr_bytes,
           SUM(DECODE(tf.maxbytes, 0, tf.bytes, tf.maxbytes))       AS max_bytes
    FROM   dba_temp_files tf
    GROUP  BY tf.tablespace_name
),
temp_used AS (
    SELECT tablespace_name, SUM(bytes_used) AS used_bytes
    FROM   v$temp_space_header
    GROUP  BY tablespace_name
),
usage AS (
    SELECT p.tablespace_name, 'PERMANENT' AS ts_type, p.auto_ext,
           p.curr_bytes, p.max_bytes,
           p.curr_bytes - NVL(f.free_bytes, 0) AS used_bytes
    FROM   perm p
    LEFT   JOIN perm_free f ON f.tablespace_name = p.tablespace_name
    UNION ALL
    SELECT t.tablespace_name, 'TEMPORARY', t.auto_ext,
           t.curr_bytes, t.max_bytes,
           NVL(u.used_bytes, 0)
    FROM   temp t
    LEFT   JOIN temp_used u ON u.tablespace_name = t.tablespace_name
)
SELECT tablespace_name,
       ts_type,
       auto_ext,
       ROUND(curr_bytes / POWER(1024, 3), 2)                   AS curr_size_gb,
       ROUND(used_bytes / POWER(1024, 3), 2)                   AS used_gb,
       ROUND((curr_bytes - used_bytes) / POWER(1024, 3), 2)    AS free_gb,
       ROUND(used_bytes * 100 / NULLIF(curr_bytes, 0), 2)      AS ts_pct_used,
       ROUND(max_bytes / POWER(1024, 3), 2)                    AS max_size_gb,
       ROUND(used_bytes * 100 / NULLIF(max_bytes, 0), 2)       AS max_pct_used
FROM   usage
ORDER  BY max_pct_used DESC NULLS LAST;
