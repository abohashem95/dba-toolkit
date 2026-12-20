/*
 * asm_diskgroup_space.sql
 *
 * Purpose : Shows total, used and free space and percent free for every ASM disk group.
 * Tested  : 19c (written from standard V$ASM views, run on a test system first)
 * Changes : None. Read-only.
 * Usage   : Connect to the ASM instance: sqlplus / as sysasm @asm_diskgroup_space.sql
 *
 * Author  : Mohamed Abouhashem
 */
SET LINESIZE 200 PAGESIZE 100
COL name FOR A20

SELECT name,
       ROUND(total_mb / 1024)             AS total_gb,
       ROUND((total_mb - free_mb) / 1024) AS used_gb,
       ROUND(free_mb / 1024)              AS free_gb,
       ROUND(100 * free_mb / total_mb, 2) AS pct_free,
       state,
       type
  FROM v$asm_diskgroup
 ORDER BY pct_free;
