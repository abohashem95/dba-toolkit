# 🔴 Oracle Database

Scripts grouped by task. Every script starts with a header that says what it does, which versions it was tested on, and whether it changes anything.

> 🤖 This page is generated from the script headers. 🆕 New scripts are added regularly.

## 📑 Contents

- [📡 Monitoring](#monitoring) (1)
- [💾 Backup and recovery](#backup-recovery) (1)
- [🗄️ Storage and space](#storage) (1)

## 📡 Monitoring
<a id="monitoring"></a>

| Script | What it does |
|---|---|
| [log_switch_frequency.sql](monitoring/log_switch_frequency.sql) | Redo log switches per day and per hour, per RAC instance. |

## 💾 Backup and recovery
<a id="backup-recovery"></a>

| Script | What it does |
|---|---|
| [rman_backup_status.sql](backup-recovery/rman_backup_status.sql) | Recent RMAN jobs, split into database backups and archivelog backups, with status, duration and output size. |

## 🗄️ Storage and space
<a id="storage"></a>

| Script | What it does |
|---|---|
| [tablespace_usage.sql](storage/tablespace_usage.sql) | Space usage for every permanent and temporary tablespace, including how close each one is to its autoextend maximum. |

⬅️ [Back to all technologies](../README.md)
