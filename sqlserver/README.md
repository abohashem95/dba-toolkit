# 🟥 Microsoft SQL Server

Scripts grouped by task. Every script starts with a header that says what it does, which versions it was tested on, and whether it changes anything.

> 🤖 This page is generated from the script headers. 🆕 New scripts are added regularly.

## 📑 Contents

- [📡 Monitoring](#monitoring) (3)
- [⚡ Performance tuning](#performance) (1)
- [🛡️ High availability](#high-availability) (2)
- [🗄️ Storage and space](#storage) (2)
- [🔐 Security](#security) (3)
- [🧹 Maintenance](#maintenance) (4)
- [🚑 Troubleshooting](#troubleshooting) (1)

## 📡 Monitoring
<a id="monitoring"></a>

| Script | What it does |
|---|---|
| [dbadash (guide)](monitoring/dbadash/README.md) | How I set up monitoring and email alerting for about 30 SQL Server instances on mixed versions, so the team learns about problems the same day instead of finding them later. |
| [kill_sessions.sql](monitoring/kill_sessions.sql) | Preview and, only when confirmed, kill user sessions filtered by database, login, application, host, idle time or open transaction. |
| [tempdb_usage_by_session.sql](monitoring/tempdb_usage_by_session.sql) | Who is filling tempdb right now. |

## ⚡ Performance tuning
<a id="performance"></a>

| Script | What it does |
|---|---|
| [data_compression_review.sql](performance/data_compression_review.sql) | Find large uncompressed tables and indexes, estimate ROW and PAGE savings, and check the update/scan mix before compressing. |

## 🛡️ High availability
<a id="high-availability"></a>

| Script | What it does |
|---|---|
| [ag_health.sql](high-availability/ag_health.sql) | Always On Availability Group health in one place: 1. |
| [replication/p2p_add_drop_article.sql](high-availability/replication/p2p_add_drop_article.sql) | Add or drop a table article in an existing peer-to-peer replication topology, with pre-checks and verification on every node. |

## 🗄️ Storage and space
<a id="storage"></a>

| Script | What it does |
|---|---|
| [largest_tables.sql](storage/largest_tables.sql) | Rank tables by reserved space with row count, data, index and unused size, plus totals per schema. |
| [table_row_counts.sql](storage/table_row_counts.sql) | List user tables with row count and reserved/used space, largest first, without scanning the tables. |

## 🔐 Security
<a id="security"></a>

| Script | What it does |
|---|---|
| [database_role_members.sql](security/database_role_members.sql) | List database users with their login, type and database roles, to review who has what in a database. |
| [security_audit_overview.sql](security/security_audit_overview.sql) | One-pass security overview of a SQL Server instance: logins, server roles, database roles, explicit permissions, CLR assemblies and endpoints. |
| [sensitive_column_discovery.sql](security/sensitive_column_discovery.sql) | Find columns whose names suggest personal data (phone, mail, card, national id) as a start for a masking review. |

## 🧹 Maintenance
<a id="maintenance"></a>

| Script | What it does |
|---|---|
| [change_database_collation.sql](maintenance/change_database_collation.sql) | Change a database default collation safely: pre-checks for blockers, the guarded ALTER, and a list of columns still on the old collation. |
| [object_search.sql](maintenance/object_search.sql) | Search a database for objects, constraints, columns and code by name, and list recently changed procedures, views and functions. |
| [rename_database.sql](maintenance/rename_database.sql) | Rename a SQL Server database safely, with a check for the target name and a rollback of single-user mode. |
| [transaction_log_review.sql](maintenance/transaction_log_review.sql) | Show why transaction logs are large or not truncating, and generate (not run) safe log backup and one-time shrink commands. |

## 🚑 Troubleshooting
<a id="troubleshooting"></a>

| Script | What it does |
|---|---|
| [corruption_checkdb_repair.sql](troubleshooting/corruption_checkdb_repair.sql) | Investigate SQL Server database corruption (suspect pages, CHECKDB, backup history) and choose the safest recovery path. |

⬅️ [Back to all technologies](../README.md)
