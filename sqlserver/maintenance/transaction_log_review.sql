/*
 * transaction_log_review.sql
 *
 * Purpose : Show why transaction logs are large or not truncating, and generate
 *           (not run) safe log backup and one-time shrink commands.
 * Tested  : Written for SQL Server 2016 SP2 and later (sys.dm_db_log_stats)
 * Changes : None. Read-only. The generated commands are returned as text.
 * Usage   : Set the two thresholds, run in SSMS, read the report, then copy
 *           only the commands you agree with. Replace <BACKUP_DIR>.
 *
 * WARNING : Never back up a log to the NUL device to free space. It discards
 *           the log records and breaks the log chain, so point-in-time restore
 *           is lost until the next full or differential backup.
 *           Do not schedule shrinks: the log grows again, and every growth
 *           stalls writes and can add many small VLFs.
 *
 * Author  : Mohamed Abouhashem
 */

SET NOCOUNT ON;

DECLARE @MinLogMB    int = 4096;   -- suggest a shrink only for logs above this
DECLARE @TargetLogMB int = 1024;   -- size to shrink to: cover your peak workload

-- 1. Log size, usage and what is holding truncation
SELECT d.name                                              AS database_name,
       d.recovery_model_desc,
       d.log_reuse_wait_desc,
       CAST(ls.total_log_size_mb  AS decimal(18, 1))       AS log_size_mb,
       CAST(ls.active_log_size_mb AS decimal(18, 1))       AS active_log_mb,
       CAST(100.0 * ls.active_log_size_mb
            / NULLIF(ls.total_log_size_mb, 0) AS decimal(5, 1)) AS active_pct,
       ls.total_vlf_count,
       ls.log_backup_time                                  AS last_log_backup,
       CAST(ls.log_since_last_log_backup_mb AS decimal(18, 1)) AS since_log_backup_mb
  FROM sys.databases AS d
 CROSS APPLY sys.dm_db_log_stats(d.database_id) AS ls
 WHERE d.state_desc = N'ONLINE'
 ORDER BY ls.total_log_size_mb DESC;

/*
 * How to read log_reuse_wait_desc
 *   LOG_BACKUP          schedule (or fix) log backups, or switch to SIMPLE if
 *                       point-in-time restore is really not required
 *   ACTIVE_TRANSACTION  find the oldest transaction: DBCC OPENTRAN
 *   AVAILABILITY_REPLICA / DATABASE_MIRRORING  a secondary is behind or down
 *   REPLICATION         Log Reader Agent (or CDC capture job) is behind
 *   NOTHING             log can be reused; shrink only after abnormal growth
 */

-- 2. Candidate commands for oversized logs that are mostly empty
SELECT d.name AS database_name,
       CASE WHEN d.recovery_model_desc <> N'SIMPLE' THEN
            N'BACKUP LOG ' + QUOTENAME(d.name)
          + N' TO DISK = N''<BACKUP_DIR>\'
          + REPLACE(d.name, N'''', N'''''')
          + N'_' + FORMAT(SYSDATETIME(), 'yyyyMMdd_HHmmss')
          + N'.trn'' WITH CHECKSUM, COMPRESSION;'
       END                                                 AS step1_log_backup,
       N'USE ' + QUOTENAME(d.name) + N'; DBCC SHRINKFILE (N'''
          + REPLACE(mf.name, N'''', N'''''') + N''', '
          + CAST(@TargetLogMB AS nvarchar(20)) + N');'     AS step2_shrink_once
  FROM sys.databases    AS d
  JOIN sys.master_files AS mf
    ON mf.database_id = d.database_id
   AND mf.type_desc   = N'LOG'
 WHERE d.database_id > 4
   AND d.state_desc = N'ONLINE'
   AND d.is_read_only = 0
   AND d.log_reuse_wait_desc IN (N'NOTHING', N'LOG_BACKUP')
   AND mf.size / 128 > @MinLogMB
   AND mf.size / 128 > @TargetLogMB
 ORDER BY mf.size DESC;
