# 🐬 MySQL / MariaDB

Scripts grouped by task. Every script starts with a header that says what it does, which versions it was tested on, and whether it changes anything.

> 🤖 This page is generated from the script headers. 🆕 New scripts are added regularly.

## 📑 Contents

- [🩺 Health check](#health-check) (1)
- [📡 Monitoring](#monitoring) (2)
- [💾 Backup and recovery](#backup-recovery) (5)
- [🛡️ High availability](#high-availability) (3)
- [🗄️ Storage and space](#storage) (1)
- [🔐 Security](#security) (4)
- [🧱 Installation](#installation) (3)
- [🧹 Maintenance](#maintenance) (1)

## 🩺 Health check
<a id="health-check"></a>

| Script | What it does |
|---|---|
| [config_review.sql](health-check/config_review.sql) | Show the MySQL settings that most often need tuning, with the values the server is using and the status counters that tell you whether to change them. |

## 📡 Monitoring
<a id="monitoring"></a>

| Script | What it does |
|---|---|
| [connections_by_user_host.sql](monitoring/connections_by_user_host.sql) | Count current connections per user and client host, with totals, and compare them with max_connections. |
| [lock_waits.sql](monitoring/lock_waits.sql) | Find who is blocking whom in MySQL, list long-running transactions and open tables in use. |

## 💾 Backup and recovery
<a id="backup-recovery"></a>

| Script | What it does |
|---|---|
| [mysqldump_backup_restore.sh](backup-recovery/mysqldump_backup_restore.sh) | Logical backup of one MySQL / MariaDB database with mysqldump (consistent, includes routines, triggers and events) and a guarded restore. |
| [xtrabackup (guide)](backup-recovery/xtrabackup/README.md) | Weekly full backups, hourly incrementals, and a safe prepare and restore, using three scripts that work together. |
| [xtrabackup/xtrabackup_full.sh](backup-recovery/xtrabackup/xtrabackup_full.sh) | Start a new backup set with a full physical backup, point the "current" symlink at it, and remove backup sets older than KEEP_SETS. |
| [xtrabackup/xtrabackup_incremental.sh](backup-recovery/xtrabackup/xtrabackup_incremental.sh) | Take an incremental backup on top of the latest backup in the current set (the full backup, or the last incremental). |
| [xtrabackup/xtrabackup_prepare_restore.sh](backup-recovery/xtrabackup/xtrabackup_prepare_restore.sh) | Prepare a backup set (full + its incrementals, in order) in a separate work directory, then optionally restore it into an empty MySQL data directory. |

## 🛡️ High availability
<a id="high-availability"></a>

| Script | What it does |
|---|---|
| [galera/galera_status.sql](high-availability/galera/galera_status.sql) | Check the health of a Galera cluster node: cluster size, node state, sync status and flow control. |
| [proxysql-keepalived/check_proxysql.sh](high-availability/proxysql-keepalived/check_proxysql.sh) | Health check for keepalived: exit 0 when ProxySQL is running and its admin port answers, 1 otherwise. |
| [proxysql-keepalived/keepalived_proxysql.conf](high-availability/proxysql-keepalived/keepalived_proxysql.conf) | Template for a floating virtual IP across two ProxySQL servers, moved by keepalived when ProxySQL fails. |

## 🗄️ Storage and space
<a id="storage"></a>

| Script | What it does |
|---|---|
| [database_and_table_size.sql](storage/database_and_table_size.sql) | Show the size of every database, the largest tables in one database, and the oldest table creation time per database. |

## 🔐 Security
<a id="security"></a>

| Script | What it does |
|---|---|
| [audit/mariadb_server_audit.sql](security/audit/mariadb_server_audit.sql) | Enable the MariaDB Audit Plugin (server_audit) to log connections, DDL and DML to a rotating file. |
| [audit/percona_audit_log.sql](security/audit/percona_audit_log.sql) | Enable the Percona Server audit log plugin with JSON output and size-based rotation. |
| [create_application_user.sql](security/create_application_user.sql) | Create least-privilege MySQL / MariaDB application accounts (runtime and schema owner), with optional ProxySQL registration. |
| [create_backup_user.sql](security/create_backup_user.sql) | Create a least-privilege MySQL / MariaDB account for logical (mysqldump) and physical (XtraBackup) backups. |

## 🧱 Installation
<a id="installation"></a>

| Script | What it does |
|---|---|
| [galera (guide)](installation/galera/README.md) | Step-by-step setup of a MariaDB Galera cluster on RHEL-compatible Linux, including restart after a full outage. |
| [lower_case_table_names.md](installation/lower_case_table_names.md) | How to run MySQL 8.0 with case-insensitive table names on Linux, and why it can only be chosen when the data directory is created. |
| [mysql_server_install_linux.md](installation/mysql_server_install_linux.md) | Package install of MySQL Community or Percona Server 8.0, with the data directory on its own LVM volume and first-run hardening. |

## 🧹 Maintenance
<a id="maintenance"></a>

| Script | What it does |
|---|---|
| [generate_foreign_key_ddl.sql](maintenance/generate_foreign_key_ddl.sql) | Generate the DROP, ADD and orphan-check statements for all foreign keys of a database, for reloads and migrations. |

⬅️ [Back to all technologies](../README.md)
