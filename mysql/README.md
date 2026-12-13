# 🐬 MySQL / MariaDB

Scripts grouped by task. Every script starts with a header that says what it does, which versions it was tested on, and whether it changes anything.

> 🤖 This page is generated from the script headers. 🆕 New scripts are added regularly.

## 📑 Contents

- [💾 Backup and recovery](#backup-recovery) (5)
- [🔐 Security](#security) (1)

## 💾 Backup and recovery
<a id="backup-recovery"></a>

| Script | What it does |
|---|---|
| [mysqldump_backup_restore.sh](backup-recovery/mysqldump_backup_restore.sh) | Logical backup of one MySQL / MariaDB database with mysqldump (consistent, includes routines, triggers and events) and a guarded restore. |
| [xtrabackup (guide)](backup-recovery/xtrabackup/README.md) | Weekly full backups, hourly incrementals, and a safe prepare and restore, using three scripts that work together. |
| [xtrabackup/xtrabackup_full.sh](backup-recovery/xtrabackup/xtrabackup_full.sh) | Start a new backup set with a full physical backup, point the "current" symlink at it, and remove backup sets older than KEEP_SETS. |
| [xtrabackup/xtrabackup_incremental.sh](backup-recovery/xtrabackup/xtrabackup_incremental.sh) | Take an incremental backup on top of the latest backup in the current set (the full backup, or the last incremental). |
| [xtrabackup/xtrabackup_prepare_restore.sh](backup-recovery/xtrabackup/xtrabackup_prepare_restore.sh) | Prepare a backup set (full + its incrementals, in order) in a separate work directory, then optionally restore it into an empty MySQL data directory. |

## 🔐 Security
<a id="security"></a>

| Script | What it does |
|---|---|
| [create_backup_user.sql](security/create_backup_user.sql) | Create a least-privilege MySQL / MariaDB account for logical (mysqldump) and physical (XtraBackup) backups. |

⬅️ [Back to all technologies](../README.md)
