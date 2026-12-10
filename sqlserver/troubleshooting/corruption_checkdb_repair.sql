/*
 * corruption_checkdb_repair.sql
 *
 * Purpose : Investigate SQL Server database corruption (suspect pages, CHECKDB,
 *           backup history) and choose the safest recovery path.
 * Tested  : Written for SQL Server 2012 and later
 * Changes : Sections 1-4 change no user data. Sections 5-7 restore or repair
 *           and are commented out on purpose.
 * Usage   : Set @Db, run sections 1-4, keep the full CHECKDB output, then pick
 *           ONE recovery path.
 *
 * Author  : Mohamed Abouhashem
 */

SET NOCOUNT ON;

DECLARE @Db sysname = N'<DB_NAME>';

-- 1. Database state and page verification (CHECKSUM is the recommended setting)
SELECT name, state_desc, user_access_desc, recovery_model_desc, page_verify_option_desc
  FROM sys.databases
 WHERE name = @Db;

-- 2. Pages already reported as damaged. msdb keeps at most 1000 rows.
SELECT DB_NAME(database_id) AS database_name,
       file_id,
       page_id,
       CASE event_type
            WHEN 1 THEN '823 or 824 error'
            WHEN 2 THEN 'bad checksum'
            WHEN 3 THEN 'torn page'
            WHEN 4 THEN 'restored'
            WHEN 5 THEN 'repaired by DBCC'
            WHEN 7 THEN 'deallocated by DBCC'
       END AS event,
       error_count,
       last_update_date
  FROM msdb.dbo.suspect_pages
 WHERE database_id = DB_ID(@Db)
 ORDER BY last_update_date DESC;

-- 3. Recent backups: what can you restore from?
SELECT TOP (50)
       b.backup_start_date,
       b.backup_finish_date,
       CASE b.type WHEN 'D' THEN 'full' WHEN 'I' THEN 'differential'
                   WHEN 'L' THEN 'log'  ELSE b.type END AS backup_type,
       b.is_copy_only,
       b.has_backup_checksums,
       b.is_damaged,
       m.physical_device_name
  FROM msdb.dbo.backupset         AS b
  JOIN msdb.dbo.backupmediafamily AS m ON m.media_set_id = b.media_set_id
 WHERE b.database_name = @Db
 ORDER BY b.backup_finish_date DESC;

-- 4. Full consistency check. I/O heavy: on a large database consider running it
--    against a restored copy. Read the last lines: they name the minimum repair
--    level CHECKDB would need.
DBCC CHECKDB (@Db) WITH NO_INFOMSGS, ALL_ERRORMSGS;

/*
 * How to read the result
 *   - Only nonclustered indexes damaged (index_id > 1): rebuilding those
 *     indexes offline (disable, then rebuild) usually fixes it without loss.
 *   - A few data pages: page restore (section 5).
 *   - Widespread damage: restore the database (section 6).
 *   - No usable backup: section 7, and expect to lose data.
 *   In every case find the cause (storage, driver, memory), or it will return.
 *   In an availability group or mirroring, also check automatic page repair in
 *   sys.dm_hadr_auto_page_repair / sys.dm_db_mirroring_auto_page_repair.
 */

/*
 * 5. Page restore (FULL or BULK_LOGGED recovery, unbroken log chain).
 *    Take the tail-log backup after the first restores, apply it last.
 *
 *    USE master;
 *    RESTORE DATABASE [<DB_NAME>] PAGE = '<FILE_ID>:<PAGE_ID>'
 *       FROM DISK = N'<BACKUP_DIR>\<FULL_BACKUP>.bak' WITH NORECOVERY;
 *    RESTORE LOG [<DB_NAME>]
 *       FROM DISK = N'<BACKUP_DIR>\<LOG_BACKUP>.trn'  WITH NORECOVERY;  -- all, in order
 *    BACKUP LOG [<DB_NAME>] TO DISK = N'<BACKUP_DIR>\<DB_NAME>_tail.trn';
 *    RESTORE LOG [<DB_NAME>]
 *       FROM DISK = N'<BACKUP_DIR>\<DB_NAME>_tail.trn' WITH NORECOVERY;
 *    RESTORE DATABASE [<DB_NAME>] WITH RECOVERY;
 */

/*
 * 6. Full restore. Save the tail of the log first, then restore into a NEW
 *    database name so the damaged one stays available for salvage.
 *
 *    BACKUP LOG [<DB_NAME>] TO DISK = N'<BACKUP_DIR>\<DB_NAME>_tail.trn'
 *       WITH NO_TRUNCATE;      -- add CONTINUE_AFTER_ERROR only if it fails
 *
 *    RESTORE DATABASE [<DB_NAME>_restored]
 *       FROM DISK = N'<BACKUP_DIR>\<FULL_BACKUP>.bak'
 *       WITH MOVE N'<LOGICAL_DATA>' TO N'<DATA_DIR>\<DB_NAME>_restored.mdf',
 *            MOVE N'<LOGICAL_LOG>'  TO N'<LOG_DIR>\<DB_NAME>_restored.ldf',
 *            NORECOVERY;
 *    -- latest differential, then every log backup, then the tail
 *    RESTORE DATABASE [<DB_NAME>_restored] WITH RECOVERY;
 */

/*
 * 7. LAST RESORT: repair with data loss.
 *    WARNING: this deallocates whatever it cannot fix. Rows disappear, foreign
 *    keys and business rules can be left broken, and it cannot be undone.
 *    Copy the data and log files (database offline) or take a snapshot of the
 *    storage first, and get written approval from the data owner.
 *    EMERGENCY mode is needed only when the database cannot be opened normally.
 *
 *    USE master;
 *    ALTER DATABASE [<DB_NAME>] SET EMERGENCY;
 *    ALTER DATABASE [<DB_NAME>] SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
 *    DBCC CHECKDB (N'<DB_NAME>', REPAIR_ALLOW_DATA_LOSS)
 *         WITH NO_INFOMSGS, ALL_ERRORMSGS;
 *    DBCC CHECKDB (N'<DB_NAME>') WITH NO_INFOMSGS, ALL_ERRORMSGS;  -- verify
 *    ALTER DATABASE [<DB_NAME>] SET MULTI_USER;
 *
 *    USE [<DB_NAME>];
 *    DBCC CHECKCONSTRAINTS WITH ALL_CONSTRAINTS;  -- find broken references
 *    -- then take a new full backup
 */
