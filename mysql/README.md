# 🐬 MySQL / MariaDB

Scripts grouped by task. Every script starts with a header that says what it does, which versions it was tested on, and whether it changes anything.

> 🤖 This page is generated from the script headers. 🆕 New scripts are added regularly.

## 📑 Contents

- [💾 Backup and recovery](#backup-recovery) (2)

## 💾 Backup and recovery
<a id="backup-recovery"></a>

| Script | What it does |
|---|---|
| [xtrabackup (guide)](backup-recovery/xtrabackup/README.md) | Weekly full backups, hourly incrementals, and a safe prepare and restore, using three scripts that work together. |
| [xtrabackup/xtrabackup_full.sh](backup-recovery/xtrabackup/xtrabackup_full.sh) | Start a new backup set with a full physical backup, point the "current" symlink at it, and remove backup sets older than KEEP_SETS. |

⬅️ [Back to all technologies](../README.md)
