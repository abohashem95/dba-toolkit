# 🔴 Oracle Database

Scripts grouped by task. Every script starts with a header that says what it does, which versions it was tested on, and whether it changes anything.

> 🤖 This page is generated from the script headers. 🆕 New scripts are added regularly.

## 📑 Contents

- [🩺 Health check](#health-check) (1)
- [📡 Monitoring](#monitoring) (6)
- [⚡ Performance tuning](#performance) (4)
- [💾 Backup and recovery](#backup-recovery) (2)
- [🛡️ High availability](#high-availability) (5)
- [🗄️ Storage and space](#storage) (11)
- [🔐 Security](#security) (10)
- [🧱 Installation](#installation) (4)
- [⬆️ Patching and upgrade](#patching-upgrade) (4)
- [🧹 Maintenance](#maintenance) (6)
- [🚑 Troubleshooting](#troubleshooting) (2)

## 🩺 Health check
<a id="health-check"></a>

| Script | What it does |
|---|---|
| [daily_health_check.sql](health-check/daily_health_check.sql) | One-page morning check for an Oracle database (single instance or RAC): instances, alert log errors, Data Guard apply gap, last RMAN jobs, ASM space, FRA, tablespaces, blocking locks and failed scheduler jobs. |

## 📡 Monitoring
<a id="monitoring"></a>

| Script | What it does |
|---|---|
| [archive_log_generation.sql](monitoring/archive_log_generation.sql) | Show the number and size of archived redo logs generated per day over the last N days. |
| [generate_kill_session_commands.sql](monitoring/generate_kill_session_commands.sql) | Generate ALTER SYSTEM KILL SESSION statements for all sessions of one database user on every RAC instance, for review before running. |
| [locked_objects_and_blocking.sql](monitoring/locked_objects_and_blocking.sql) | Shows who is blocking whom across all instances, which objects are locked by open transactions, and by which sessions. |
| [log_switch_frequency.sql](monitoring/log_switch_frequency.sql) | Redo log switches per day and per hour, per RAC instance. |
| [long_running_sessions.sql](monitoring/long_running_sessions.sql) | Lists user sessions that have been active too long, with a WARNING/CRITICAL level and long-operation progress. |
| [resource_limit_history.sql](monitoring/resource_limit_history.sql) | Shows the history of instance resource usage (sessions, processes, ...) against its limit from AWR snapshots. |

## ⚡ Performance tuning
<a id="performance"></a>

| Script | What it does |
|---|---|
| [long_running_sql_awr.sql](performance/long_running_sql_awr.sql) | Finds SQL statements that consumed a lot of elapsed time in AWR history, and shows what a given user was running in a time window (ASH). |
| [memory_sizing_estimate.sql](performance/memory_sizing_estimate.sql) | Reports SGA and PGA usage and estimates instance memory needed if all PROCESSES slots were used. |
| [sql_plan_history.sql](performance/sql_plan_history.sql) | Shows every execution plan a SQL_ID has used, with per-execution cost from AWR and the cursor cache, to spot plan changes. |
| [stats_last_analyzed.sql](performance/stats_last_analyzed.sql) | Shows how fresh optimizer statistics are, per schema, table, partition, column and index. |

## 💾 Backup and recovery
<a id="backup-recovery"></a>

| Script | What it does |
|---|---|
| [rman_backup_status.sql](backup-recovery/rman_backup_status.sql) | Recent RMAN jobs, split into database backups and archivelog backups, with status, duration and output size. |
| [rman_full_backup.sh](backup-recovery/rman_full_backup.sh) | Takes an online RMAN backup to disk of the whole database or one PDB, with archived logs, control file and SPFILE. |

## 🛡️ High availability
<a id="high-availability"></a>

| Script | What it does |
|---|---|
| [data-guard/apply_lag_check.sql](high-availability/data-guard/apply_lag_check.sql) | Shows Data Guard transport and apply lag, the last log received and applied per thread, and any archive gap. |
| [data-guard/protection_modes.md](high-availability/data-guard/protection_modes.md) | How to move between Maximum Performance, Availability and Protection with the broker, verify the result and recover when the primary will not open. |
| [data-guard/standby_build_rman_restore.md](high-availability/data-guard/standby_build_rman_restore.md) | Step-by-step runbook to seed a physical standby database from an RMAN backup of the primary, with datafile relocation and standby redo logs. |
| [grid_infrastructure_commands.md](high-availability/grid_infrastructure_commands.md) | A quick reference for stopping, starting and checking Oracle Clusterware, ASM, listeners and databases on RAC and Oracle Restart. |
| [pdb_and_rac_services.sql](high-availability/pdb_and_rac_services.sql) | Create, list, start and remove database services for a PDB and a RAC / Data Guard setup (srvctl and DBMS_SERVICE), plus the ORA-12516 listener check. |

## 🗄️ Storage and space
<a id="storage"></a>

| Script | What it does |
|---|---|
| [asm/asm_add_drop_disk_runbook.sql](storage/asm/asm_add_drop_disk_runbook.sql) | Runbook of the statements to add disks to, or drop a disk from, an ASM disk group and control the rebalance. |
| [asm/asm_diskgroup_space.sql](storage/asm/asm_diskgroup_space.sql) | Shows total, used and free space and percent free for every ASM disk group. |
| [asm/asm_disks_overview.sql](storage/asm/asm_disks_overview.sql) | Lists every ASM disk with its disk group, size, free space and header status (finds unused candidate disks). |
| [asm/asm_rebalance_status.sql](storage/asm/asm_rebalance_status.sql) | Shows running ASM rebalance operations with progress and estimated minutes left, across all instances. |
| [asm/move_files_between_diskgroups.md](storage/asm/move_files_between_diskgroups.md) | How to move datafiles, tempfiles and the password file from one ASM disk group to another. |
| [asm/oracleasm_disks.sh](storage/asm/oracleasm_disks.sh) | Lists, labels and removes ASMLib (oracleasm) disks on Linux, refusing partitions that already hold data. |
| [database_size.sql](storage/database_size.sql) | Reports the physical size of the database by file type, the size of each PDB and the largest application schemas. |
| [datafile_usage.sql](storage/datafile_usage.sql) | List every datafile with its tablespace, size, maximum autoextend size and whether it can still grow. |
| [fra_usage.sql](storage/fra_usage.sql) | Fast Recovery Area (FRA) usage: total, used, reclaimable, real "% full" (what is left after Oracle can reclaim obsolete files), and which file types use the space. |
| [tablespace_usage.sql](storage/tablespace_usage.sql) | Space usage for every permanent and temporary tablespace, including how close each one is to its autoextend maximum. |
| [undo_usage_and_retention.sql](storage/undo_usage_and_retention.sql) | Shows undo tablespace usage, retention against the longest query, a size estimate and recent ORA-01555 errors. |

## 🔐 Security
<a id="security"></a>

| Script | What it does |
|---|---|
| [auditing/audit_trail_purge_job.sql](security/auditing/audit_trail_purge_job.sql) | Creates a scheduled DBMS_AUDIT_MGMT job that purges the standard audit trail (SYS.AUD$) so it does not fill SYSTEM/SYSAUX. |
| [auditing/audit_trail_queries.sql](security/auditing/audit_trail_queries.sql) | Reads the traditional Oracle audit trail: failed logins, recent sessions, DML by object or action, and configured audit options. |
| [auditing/unified_audit_purge.sql](security/auditing/unified_audit_purge.sql) | Reports unified audit trail size and purge history, with guarded steps to purge records older than a retention period. |
| [create_backup_user.sql](security/create_backup_user.sql) | Create a dedicated least-privilege backup user that connects with the SYSBACKUP privilege for RMAN. |
| [create_schema_and_monitoring_user.sql](security/create_schema_and_monitoring_user.sql) | Creates an application schema (own tablespace, quota, minimal privileges) and a separate read-only monitoring user. |
| [dbsat_setup.sh](security/dbsat_setup.sh) | Creates the least-privilege collection user for Oracle Database Security Assessment Tool (DBSAT) and runs a collect + report cycle. |
| [inactive_users.sql](security/inactive_users.sql) | Lists open database accounts that have not logged in for N days or never logged in, as candidates for locking. |
| [password_expiry_report.sql](security/password_expiry_report.sql) | Shows effective password limits per profile and the accounts that are expired, locked or about to expire. |
| [sensitive_column_discovery.sql](security/sensitive_column_discovery.sql) | Find columns whose names suggest personal data (phone, mail, card, national id) in a schema as a start for a masking review. |
| [user_privileges_report.sql](security/user_privileges_report.sql) | Lists everything one database user can do: roles (including nested ones), system and object privileges, quotas and admin rights. |

## 🧱 Installation
<a id="installation"></a>

| Script | What it does |
|---|---|
| [dbca_silent_create_database.sh](installation/dbca_silent_create_database.sh) | Creates an Oracle database silently with DBCA: multitenant CDB or non-CDB, on ASM (RAC) or on a file system. |
| [rac_19c_add_node.md](installation/rac_19c_add_node.md) | Runbook for extending an Oracle 19c RAC cluster with one more node: pre-checks, Grid Infrastructure, database home and the new instance. |
| [rac_19c_install.md](installation/rac_19c_install.md) | Runbook for building a two-node Oracle 19c RAC on prepared Linux servers, from the cluster pre-check to the first database. |
| [rac_19c_node_prep.sh](installation/rac_19c_node_prep.sh) | Prepares a Linux node for Oracle 19c RAC: packages, OS groups and users, directories and shell environment. |

## ⬆️ Patching and upgrade
<a id="patching-upgrade"></a>

| Script | What it does |
|---|---|
| [apply_ru_rac_opatchauto.md](patching-upgrade/apply_ru_rac_opatchauto.md) | Runbook for patching a two-node Oracle 19c RAC (Grid Infrastructure and database homes) node by node with opatchauto. |
| [apply_ru_single_instance.md](patching-upgrade/apply_ru_single_instance.md) | Step-by-step runbook for applying a Release Update to a single-instance Oracle 19c home on Linux with OPatch and datapatch. |
| [patch_level_check.sql](patching-upgrade/patch_level_check.sql) | Verifies the patch level of the CDB and every PDB: datapatch history, invalid components and pending plug-in violations. |
| [pdb_clone_and_migrate.md](patching-upgrade/pdb_clone_and_migrate.md) | Runbook for moving databases between Oracle 19c containers: remote PDB clone, non-CDB to PDB conversion, and unplug and plug with an XML manifest. |

## 🧹 Maintenance
<a id="maintenance"></a>

| Script | What it does |
|---|---|
| [adrci_purge.sh](maintenance/adrci_purge.sh) | Purge old ADR diagnostic data (alert, incident, trace, cdump, HM, log) for every ADR home of the current Oracle or Grid environment. |
| [archivelog_cleanup.sh](maintenance/archivelog_cleanup.sh) | Deletes archived redo logs older than a retention window with RMAN, so the FRA / archive destination does not fill up. |
| [convert_table_to_interval_partitioned.sql](maintenance/convert_table_to_interval_partitioned.sql) | Converts an existing table to monthly interval partitioning online and checks the resulting partitions and sizes. |
| [drop_rac_database.sql](maintenance/drop_rac_database.sql) | Runbook to drop a RAC database, including the fix for ORA-01586 (database must be mounted EXCLUSIVE). |
| [rename_pdb.sql](maintenance/rename_pdb.sql) | Runbook to rename a pluggable database, with the checks to run before and after. |
| [resize_redo_logs.sql](maintenance/resize_redo_logs.sql) | Step-by-step redo log resize (and standby redo log recreation) for a RAC / Data Guard database, with the checks that must pass before each drop. |

## 🚑 Troubleshooting
<a id="troubleshooting"></a>

| Script | What it does |
|---|---|
| [archiver_stuck_fra_full.md](troubleshooting/archiver_stuck_fra_full.md) | How to recover from a full Fast Recovery Area that causes a hung database or ORA-03113 at startup, without deleting archived logs from the operating system. |
| [em_agent_blocked.sh](troubleshooting/em_agent_blocked.sh) | Recovers an Enterprise Manager Cloud Control agent that is blocked or not uploading (clear state, re-upload, raise incoming connection limit). |

⬅️ [Back to all technologies](../README.md)
