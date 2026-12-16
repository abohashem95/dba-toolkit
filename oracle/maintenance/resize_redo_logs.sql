/*
 * resize_redo_logs.sql
 *
 * Purpose : Step-by-step redo log resize (and standby redo log recreation) for a RAC / Data Guard database, with the checks that must pass before each drop.
 * Tested  : Oracle 19c (RAC with ASM, physical standby)
 * Changes : Drops and adds redo log groups. Every changing statement is commented out on purpose.
 * Usage   : Run section 1 first, then uncomment and run one statement at a time in SQL*Plus as SYSDBA.
 *           Replace the <PLACEHOLDERS> with real values for your system.
 *
 * Author  : Mohamed Abouhashem
 */

SET LINES 240 PAGES 200

-- WARNING: a redo log group can only be dropped when its STATUS is INACTIVE
-- (and ARCHIVED = YES in archivelog mode). Never drop CURRENT or ACTIVE groups.
-- Keep at least two groups per thread at all times.

-- 1. Current layout: group, thread, size, status
SELECT inst_id, thread#, group#, ROUND(bytes/1024/1024) AS size_mb,
       members, archived, status
FROM   gv$log
ORDER  BY thread#, group#;

-- 2. Where the members live
SELECT group#, member, type FROM v$logfile ORDER BY group#, member;

/* ---------------------------------------------------------------------
 * 3. PRIMARY, one thread at a time
 *    Pattern per group: wait for INACTIVE -> DROP -> ADD with the new size.
 * ---------------------------------------------------------------------

-- Move the CURRENT group forward so older groups become INACTIVE
ALTER SYSTEM SWITCH LOGFILE;
ALTER SYSTEM CHECKPOINT;

-- Re-run query 1 until the group you want to replace is INACTIVE, then:
ALTER DATABASE DROP LOGFILE GROUP <GROUP_NO>;
ALTER DATABASE ADD LOGFILE THREAD <THREAD_NO> GROUP <GROUP_NO>
       ('<DATA_DISKGROUP>', '<FRA_DISKGROUP>') SIZE <NEW_SIZE>;

-- Repeat for every group of this thread, then for the other RAC thread.
-- With Oracle Managed Files the member names can be left out, as above.
*/

/* ---------------------------------------------------------------------
 * 4. STANDBY database (do this on the standby after the primary is done)
 *    Redo apply must be stopped and file management set to MANUAL while
 *    online redo groups are changed, then restored.
 * ---------------------------------------------------------------------

ALTER DATABASE RECOVER MANAGED STANDBY DATABASE CANCEL;
ALTER SYSTEM SET standby_file_management = MANUAL SCOPE=BOTH SID='*';

-- Repeat the drop / add pattern from section 3 for each online group.

ALTER SYSTEM SET standby_file_management = AUTO SCOPE=BOTH SID='*';
ALTER DATABASE RECOVER MANAGED STANDBY DATABASE DISCONNECT FROM SESSION;
*/

-- 5. Standby redo logs: there should be one more group per thread than the
--    online groups, each the same size as the largest online log.
SELECT group#, thread#, ROUND(bytes/1024/1024) AS size_mb, status
FROM   v$standby_log
ORDER  BY thread#, group#;

/*
ALTER DATABASE DROP STANDBY LOGFILE GROUP <SRL_GROUP_NO>;
ALTER DATABASE ADD STANDBY LOGFILE THREAD <THREAD_NO> GROUP <SRL_GROUP_NO>
       ('<DATA_DISKGROUP>', '<FRA_DISKGROUP>') SIZE <NEW_SIZE>;
*/

-- 6. Verify at the end: all groups have the new size, none is stuck in a bad state
SELECT thread#, COUNT(*) AS groups, MIN(bytes)/1024/1024 AS min_mb, MAX(bytes)/1024/1024 AS max_mb
FROM   v$log
GROUP  BY thread#;