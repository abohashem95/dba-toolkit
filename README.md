<div align="center">

# 🧰 dba-toolkit

**Production-tested scripts for Database Administrators**

![Oracle](https://img.shields.io/badge/Oracle-F80000?style=flat-square&logo=oracle&logoColor=white) ![SQL Server](https://img.shields.io/badge/SQL%20Server-CC2927?style=flat-square&logo=microsoftsqlserver&logoColor=white) ![PostgreSQL](https://img.shields.io/badge/PostgreSQL-4169E1?style=flat-square&logo=postgresql&logoColor=white) ![MySQL](https://img.shields.io/badge/MySQL-4479A1?style=flat-square&logo=mysql&logoColor=white) ![MongoDB](https://img.shields.io/badge/MongoDB-47A248?style=flat-square&logo=mongodb&logoColor=white)

![License](https://img.shields.io/badge/license-MIT-green?style=flat-square) ![Last commit](https://img.shields.io/github/last-commit/abohashem95/dba-toolkit?style=flat-square)

</div>

Practical scripts I use as a Database Administrator across **Oracle, SQL Server, PostgreSQL, MySQL and MongoDB**.

Every script here comes from real production work. Each one has been cleaned (no hostnames, IPs, users or company data), reviewed, and documented so you can run it safely on your own systems.

## 🔎 Find what you need

Pick the technology, then the task. Each technology page lists every script with a one-line description.

<!-- INDEX:START -->
| Technology | Scripts | Topics |
|---|---|---|
| 🔴 [Oracle Database](oracle/README.md) | 52 | 🩺 Health check, 📡 Monitoring, ⚡ Performance tuning, 💾 Backup and recovery, 🛡️ High availability, 🗄️ Storage and space, 🔐 Security, 🧱 Installation, ⬆️ Patching and upgrade, 🧹 Maintenance, 🚑 Troubleshooting |
| 🟥 [Microsoft SQL Server](sqlserver/README.md) | 16 | 📡 Monitoring, ⚡ Performance tuning, 🛡️ High availability, 🗄️ Storage and space, 🔐 Security, 🧹 Maintenance, 🚑 Troubleshooting |
| 🐘 [PostgreSQL](postgresql/README.md) | 3 | 📡 Monitoring, 💾 Backup and recovery, 🛡️ High availability |
| 🐬 [MySQL / MariaDB](mysql/README.md) | 20 | 🩺 Health check, 📡 Monitoring, 💾 Backup and recovery, 🛡️ High availability, 🗄️ Storage and space, 🔐 Security, 🧱 Installation, 🧹 Maintenance |
| 🍃 [MongoDB](mongodb/README.md) | 5 | 🩺 Health check, 💾 Backup and recovery, 🧱 Installation, ⬆️ Patching and upgrade, 🧹 Maintenance |
| 🟡 [ClickHouse](clickhouse/README.md) | 1 | 🩺 Health check |
| 🐧 [Linux for DBAs](linux/README.md) | 2 | 🗄️ Storage and space, 🔐 Security |
| 🧰 [Data platform tools (Superset, Trino, Docker)](tools/README.md) | 9 | 📡 Monitoring, 🧱 Installation, 🧹 Maintenance, 🚑 Troubleshooting |
<!-- INDEX:END -->

Every technology uses the same task folders, so you always know where to look:

| Folder | What you will find |
|---|---|
| 🩺 `health-check` | daily / weekly overall checks |
| 📡 `monitoring` | sessions, locks, blocking, waits, running queries |
| ⚡ `performance` | tuning, execution plans, statistics, indexes |
| 💾 `backup-recovery` | backup, restore, point-in-time recovery, export / import |
| 🛡️ `high-availability` | RAC, Data Guard, Always On, Patroni, Galera, replica sets |
| 🗄️ `storage` | tablespaces, data files, FRA, ASM, database size |
| 🔐 `security` | users, roles, privileges, auditing, encryption |
| 🧱 `installation` | installation steps and configuration |
| ⬆️ `patching-upgrade` | patches and version upgrades |
| 🧹 `maintenance` | housekeeping and scheduled jobs |
| 🚑 `troubleshooting` | known errors and how to fix them |

Example: SQL Server blocking → `sqlserver/monitoring/`, Oracle RMAN → `oracle/backup-recovery/`.

🆕 New scripts are added regularly. ⭐ Star the repo to follow along.

## 🚀 How to use

1. Read the header of the script first. It tells you what it does, which versions it was tested on, and whether it changes anything.
2. Replace placeholders such as `<DB_NAME>` or `<BACKUP_DIR>` with your own values.
3. ✅ Run read-only checks anywhere. ⚠️ Run anything that kills sessions, drops objects or restores data **only after testing it on a non-production system**.

## 🤝 Tools I build on

Some monitoring here works alongside well-known community tools. They are not included in this repo; get them from their authors:

- [Ola Hallengren's SQL Server Maintenance Solution](https://ola.hallengren.com/)
- [sp_WhoIsActive](https://github.com/amachanic/sp_whoisactive) by Adam Machanic
- [Percona XtraBackup](https://www.percona.com/software/mysql-database/percona-xtrabackup)
- [DBADash](https://dbadash.com/) for SQL Server monitoring

## 👨‍💻 Author

**Mohamed Abouhashem** – Database Administrator
[LinkedIn](https://linkedin.com/in/abohashem95)

## 📄 License

MIT – see [LICENSE](LICENSE).
