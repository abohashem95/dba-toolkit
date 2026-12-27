/*
 * memory_sizing_estimate.sql
 *
 * Purpose : Reports SGA and PGA usage and estimates instance memory needed if all PROCESSES slots were used.
 * Tested  : 19c
 * Changes : None. Read-only.
 * Usage   : sqlplus / as sysdba @memory_sizing_estimate.sql
 *           Reports the instance you are connected to; run on each RAC instance.
 *           Run during peak load, otherwise the estimate is too low.
 *
 * Author  : Mohamed Abouhashem
 */

SET LINESIZE 180 PAGESIZE 100
COLUMN name     FORMAT A30
COLUMN value    FORMAT A20
COLUMN metric   FORMAT A55
COLUMN program  FORMAT A45 TRUNCATE
COLUMN username FORMAT A20

PROMPT
PROMPT === Memory parameters ===

SELECT name, display_value AS value
  FROM v$parameter
 WHERE name IN ('memory_target', 'sga_target', 'sga_max_size',
                'pga_aggregate_target', 'pga_aggregate_limit',
                'processes', 'cpu_count')
 ORDER BY name;

PROMPT
PROMPT === Top 15 processes by allocated PGA (MB) ===

SELECT p.spid,
       s.username,
       p.program,
       ROUND(p.pga_used_mem     / 1048576, 1) AS used_mb,
       ROUND(p.pga_alloc_mem    / 1048576, 1) AS alloc_mb,
       ROUND(p.pga_freeable_mem / 1048576, 1) AS freeable_mb,
       ROUND(p.pga_max_mem      / 1048576, 1) AS max_mb
  FROM v$process p
  LEFT JOIN v$session s ON s.paddr = p.addr
 ORDER BY p.pga_alloc_mem DESC
 FETCH FIRST 15 ROWS ONLY;

PROMPT
PROMPT === Sizing estimate (MB) ===

-- Head room is based on processes, not sessions: background processes already
-- consume PROCESSES slots, and each free slot can become one more dedicated server.
-- The per-process figure is the largest peak of any user session, so the last
-- line is a deliberately pessimistic ceiling.
WITH sga AS (
    SELECT SUM(value) AS bytes FROM v$sga
),
pga AS (
    SELECT value AS bytes FROM v$pgastat WHERE name = 'total PGA allocated'
),
usr AS (
    SELECT NVL(MAX(p.pga_max_mem), 0) AS bytes
      FROM v$process p
      JOIN v$session s ON s.paddr = p.addr
     WHERE s.type = 'USER'
       AND s.username IS NOT NULL
),
slots AS (
    SELECT TO_NUMBER(pr.value) - (SELECT COUNT(*) FROM v$process) AS free_slots
      FROM v$parameter pr
     WHERE pr.name = 'processes'
),
host AS (
    SELECT value AS bytes FROM v$osstat WHERE stat_name = 'PHYSICAL_MEMORY_BYTES'
)
SELECT metric, ROUND(bytes / 1048576) AS mb
  FROM (
        SELECT 1 AS ord, 'SGA' AS metric, sga.bytes FROM sga
        UNION ALL
        SELECT 2, 'PGA allocated now', pga.bytes FROM pga
        UNION ALL
        SELECT 3, 'Largest peak PGA of a user session', usr.bytes FROM usr
        UNION ALL
        SELECT 4, 'Required for current load (SGA + PGA)', sga.bytes + pga.bytes
          FROM sga, pga
        UNION ALL
        SELECT 5, 'Ceiling with all PROCESSES used', sga.bytes + pga.bytes + slots.free_slots * usr.bytes
          FROM sga, pga, usr, slots
        UNION ALL
        SELECT 6, 'Physical memory of the host', host.bytes FROM host
       )
 ORDER BY ord;

PROMPT
PROMPT Compare the ceiling with physical memory, leaving room for the OS, ASM/Grid and other instances.
