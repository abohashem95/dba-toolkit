/*
 * create_backup_user.sql
 *
 * Purpose : Create a least-privilege MySQL / MariaDB account for logical (mysqldump) and physical (XtraBackup) backups.
 * Tested  : MySQL 8.0, MariaDB 10.6
 * Changes : Creates one user and grants it read and backup privileges. Run as an administrative user.
 * Usage   : Replace <BACKUP_USER>, <HOST> and <PASSWORD> (use a long random value, never reuse one),
 *           then run the block for your server flavour. Restore is NOT covered here: do restores with
 *           an administrative account, so the backup account can never change data.
 *
 * Author  : Mohamed Abouhashem
 */

-- ---------------------------------------------------------------------------
-- MySQL 8.0
-- ---------------------------------------------------------------------------
CREATE USER '<BACKUP_USER>'@'<HOST>' IDENTIFIED BY '<PASSWORD>';

-- mysqldump --single-transaction --routines --triggers --events
GRANT SELECT, SHOW VIEW, TRIGGER, EVENT, PROCESS ON *.* TO '<BACKUP_USER>'@'<HOST>';

-- mysqldump needs RELOAD / FLUSH TABLES only for --master-data / --source-data and --flush-logs
GRANT RELOAD, REPLICATION CLIENT ON *.* TO '<BACKUP_USER>'@'<HOST>';

-- Routines are dumped through SHOW CREATE PROCEDURE, which needs the global SHOW_ROUTINE privilege (8.0.20+)
GRANT SHOW_ROUTINE ON *.* TO '<BACKUP_USER>'@'<HOST>';

-- Percona XtraBackup 8.0: LOCK INSTANCE FOR BACKUP and redo log access
GRANT BACKUP_ADMIN ON *.* TO '<BACKUP_USER>'@'<HOST>';
GRANT SELECT ON performance_schema.* TO '<BACKUP_USER>'@'<HOST>';

-- ---------------------------------------------------------------------------
-- MariaDB 10.5 and later (use these lines instead of the block above)
-- ---------------------------------------------------------------------------
-- CREATE USER '<BACKUP_USER>'@'<HOST>' IDENTIFIED BY '<PASSWORD>';
-- GRANT SELECT, SHOW VIEW, TRIGGER, EVENT, PROCESS, RELOAD, LOCK TABLES,
--       BINLOG MONITOR, SHOW DATABASES ON *.* TO '<BACKUP_USER>'@'<HOST>';

-- ---------------------------------------------------------------------------
-- Verify
-- ---------------------------------------------------------------------------
SHOW GRANTS FOR '<BACKUP_USER>'@'<HOST>';

-- Do not grant SUPER, ALL PRIVILEGES, INSERT, UPDATE, DELETE, DROP or GRANT OPTION to this
-- account. A backup user that can write is a second way to lose the data it protects.
