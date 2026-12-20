/*
 * asm_disks_overview.sql
 *
 * Purpose : Lists every ASM disk with its disk group, size, free space and header status (finds unused candidate disks).
 * Tested  : 19c (written from standard V$ASM views, run on a test system first)
 * Changes : None. Read-only.
 * Usage   : Connect to the ASM instance: sqlplus / as sysasm @asm_disks_overview.sql
 *
 * Author  : Mohamed Abouhashem
 */
SET LINESIZE 220 PAGESIZE 200
COL diskgroup FOR A15
COL diskname  FOR A18
COL path      FOR A40

-- Outer join so disks that belong to no disk group (CANDIDATE) are listed too.
SELECT g.name                    AS diskgroup,
       d.name                    AS diskname,
       d.total_mb,
       d.total_mb - d.free_mb    AS used_mb,
       d.free_mb,
       d.os_mb,
       d.path,
       d.header_status
  FROM v$asm_disk d
  LEFT JOIN v$asm_diskgroup g ON g.group_number = d.group_number
 ORDER BY d.group_number, d.name;

-- A large gap between TOTAL_MB and OS_MB means the OS device was resized
-- but the disk was not resized inside ASM yet.
