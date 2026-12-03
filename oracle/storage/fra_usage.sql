/*
 * fra_usage.sql
 *
 * Purpose : Fast Recovery Area (FRA) usage: total, used, reclaimable,
 *           real "% full" (what is left after Oracle can reclaim
 *           obsolete files), and which file types use the space.
 *           When the FRA hits 100% the database hangs on the next
 *           archive log switch, so alert well before that (e.g. 80%).
 * Tested  : Oracle 12c, 19c
 * Changes : None. Read-only.
 * Usage   : sqlplus / as sysdba @fra_usage.sql
 *
 * Author  : Mohamed Abouhashem
 */

SET LINESIZE 200
COLUMN name      FORMAT A30
COLUMN file_type FORMAT A25

PROMPT
PROMPT === FRA location and size ===
SELECT name,
       ROUND(space_limit       / POWER(1024, 3), 2) AS limit_gb,
       ROUND(space_used        / POWER(1024, 3), 2) AS used_gb,
       ROUND(space_reclaimable / POWER(1024, 3), 2) AS reclaimable_gb,
       number_of_files,
       ROUND(space_used * 100 / NULLIF(space_limit, 0), 1)                       AS pct_used,
       ROUND((space_used - space_reclaimable) * 100 / NULLIF(space_limit, 0), 1) AS pct_full_real
FROM   v$recovery_file_dest;

PROMPT
PROMPT === Usage by file type ===
SELECT file_type,
       percent_space_used,
       percent_space_reclaimable,
       number_of_files
FROM   v$recovery_area_usage
ORDER  BY percent_space_used DESC;

/*
 * If pct_full_real is high:
 *   - ARCHIVED LOG large and not reclaimable: archivelogs are not backed
 *     up yet, or a standby has not applied them. Check RMAN and Data Guard.
 *   - FLASHBACK LOG large: review db_flashback_retention_target or
 *     guaranteed restore points (SELECT * FROM v$restore_point).
 *   - Short-term fix: ALTER SYSTEM SET db_recovery_file_dest_size = <bigger> SCOPE=BOTH;
 *     (only if the disk group / file system really has the space)
 */
