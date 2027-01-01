/*
 * database_size.sql
 *
 * Purpose : Reports the physical size of the database by file type, the size of each PDB and the largest application schemas.
 * Tested  : 19c (CDB and PDB)
 * Changes : None. Read-only.
 * Usage   : sqlplus / as sysdba @database_size.sql   (from CDB$ROOT for the whole CDB)
 *
 * Author  : Mohamed Abouhashem
 */

SET LINESIZE 160 PAGESIZE 100

COLUMN file_type FORMAT A20
COLUMN pdb_name  FORMAT A30
COLUMN open_mode FORMAT A12
COLUMN owner     FORMAT A30

-- Allocated space on disk. The V$ views are used instead of DBA_DATA_FILES so
-- that a run from the root covers every container, not only the root's files.
-- Archived logs, flashback logs and backups are not included (see the FRA).
PROMPT === Allocated size by file type (GB)
WITH files AS (
    SELECT 'Data files' AS file_type, SUM(bytes) AS bytes
    FROM   v$datafile
    UNION ALL
    SELECT 'Temp files', SUM(bytes)
    FROM   v$tempfile
    UNION ALL
    SELECT 'Online redo logs', SUM(bytes * members)
    FROM   v$log
    UNION ALL
    SELECT 'Standby redo logs', SUM(l.bytes)
    FROM   v$standby_log l
           JOIN v$logfile f ON f.group# = l.group#
    UNION ALL
    SELECT 'Control files', SUM(block_size * file_size_blks)
    FROM   v$controlfile
)
SELECT NVL(file_type, 'TOTAL')                 AS file_type,
       ROUND(SUM(NVL(bytes, 0)) / POWER(1024, 3), 2) AS size_gb
FROM   files
GROUP  BY ROLLUP (file_type);

-- A PDB that is not open can report a size of 0.
PROMPT === Size per PDB (no rows in a non-CDB)
SELECT name                                    AS pdb_name,
       open_mode,
       ROUND(total_size / POWER(1024, 3), 2)   AS size_gb
FROM   v$pdbs
ORDER  BY total_size DESC;

-- Segment size is the space used by objects, so it is smaller than the file size.
-- Run inside a PDB to see that PDB's schemas.
PROMPT === Top 20 application schemas in the current container
SELECT s.owner,
       ROUND(SUM(s.bytes) / POWER(1024, 3), 2) AS size_gb
FROM   dba_segments s
       JOIN dba_users u ON u.username = s.owner
WHERE  u.oracle_maintained = 'N'
GROUP  BY s.owner
ORDER  BY SUM(s.bytes) DESC
FETCH  FIRST 20 ROWS ONLY;
