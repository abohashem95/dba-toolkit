/*
 * datafile_usage.sql
 *
 * Purpose : List every datafile with its tablespace, size, maximum autoextend size and whether it can still grow.
 * Tested  : 19c
 * Changes : None. Read-only.
 * Usage   : sqlplus / as sysdba @datafile_usage.sql   (in a CDB, run inside the PDB you want, or use CDB_DATA_FILES from root)
 *
 * Author  : Mohamed Abouhashem
 */

SET LINESIZE 220 PAGESIZE 200
COLUMN tablespace_name FORMAT a25
COLUMN file_name       FORMAT a70
COLUMN size_mb         FORMAT 999,999,990
COLUMN max_mb          FORMAT 999,999,990
COLUMN autoextensible  FORMAT a4

-- Used space per file is not taken from DBA_EXTENTS here: scanning it is slow on large
-- databases and the old approach took the largest free chunk, not the total free space.
-- For used/free per tablespace use DBA_TABLESPACE_USAGE_METRICS.
SELECT tablespace_name,
       file_name,
       ROUND(bytes / 1048576)                                   AS size_mb,
       autoextensible,
       ROUND(CASE WHEN autoextensible = 'YES' THEN maxbytes ELSE bytes END / 1048576) AS max_mb,
       ROUND(100 * bytes / NULLIF(CASE WHEN autoextensible = 'YES' THEN maxbytes ELSE bytes END, 0), 1) AS pct_of_max
FROM   dba_data_files
ORDER  BY tablespace_name, file_name;

-- Tablespace level view: percent used against the maximum possible size.
SELECT tablespace_name,
       ROUND(used_percent, 1) AS used_pct_of_max
FROM   dba_tablespace_usage_metrics
ORDER  BY used_percent DESC;