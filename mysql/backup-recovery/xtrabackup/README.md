# 💾 MySQL / MariaDB physical backups with Percona XtraBackup

Weekly full backups, hourly incrementals, and a safe prepare and restore, using three scripts that work together.

![MySQL](https://img.shields.io/badge/MySQL-8.0-4479A1?style=flat-square&logo=mysql&logoColor=white) ![MariaDB](https://img.shields.io/badge/MariaDB-mariabackup-003545?style=flat-square&logo=mariadb&logoColor=white) ![Bash](https://img.shields.io/badge/Bash-scripts-4EAA25?style=flat-square&logo=gnubash&logoColor=white)

## 🧩 The three scripts

| | Script | When | What it does |
|---|---|---|---|
| 📦 | [`xtrabackup_full.sh`](xtrabackup_full.sh) | weekly (e.g. Friday 01:00) | starts a new backup set with a full backup, removes old sets |
| ➕ | [`xtrabackup_incremental.sh`](xtrabackup_incremental.sh) | hourly | adds an incremental on top of the previous backup in the current set |
| ♻️ | [`xtrabackup_prepare_restore.sh`](xtrabackup_prepare_restore.sh) | when you need to restore | prepares a copy of the set and optionally restores it |

## 🗂️ Layout on disk

```
/backup/xtrabackup/
├── current -> set_20261204_0100     (symlink to the active set)
├── set_20261204_0100/
│   ├── full/
│   ├── inc_202612040200/
│   ├── inc_202612040300/
│   └── ...
└── logs/
```

🔗 Each incremental is taken against the **previous** backup (full or last
incremental), so a restore applies them in order.

## 🔐 Credentials

Keep the backup user's password out of scripts and out of `ps` output.
Create `/etc/mysql/xtrabackup.cnf`, readable only by the backup OS user:

```ini
[xtrabackup]
user=<BACKUP_USER>
password=<BACKUP_PASSWORD>
```

```bash
chmod 600 /etc/mysql/xtrabackup.cnf
```

Minimum privileges for the backup user (MySQL 8.0):

```sql
CREATE USER '<BACKUP_USER>'@'localhost' IDENTIFIED BY '<BACKUP_PASSWORD>';
GRANT RELOAD, LOCK TABLES, PROCESS, REPLICATION CLIENT, BACKUP_ADMIN ON *.* TO '<BACKUP_USER>'@'localhost';
GRANT SELECT ON performance_schema.log_status TO '<BACKUP_USER>'@'localhost';
GRANT SELECT ON performance_schema.keyring_component_status TO '<BACKUP_USER>'@'localhost';
GRANT SELECT ON performance_schema.replication_group_members TO '<BACKUP_USER>'@'localhost';
```

💡 For MariaDB, use `mariabackup` instead of `xtrabackup` (same options).

## ⏰ Cron example

```cron
0 1 * * 5   /opt/dba/xtrabackup_full.sh
0 * * * *   /opt/dba/xtrabackup_incremental.sh
```

Skip the incremental in the full-backup hour, or let it run: it simply
adds the first incremental to the new set.

## ✅ Golden rule

> ⚠️ **Test a restore regularly.** A backup you have never restored is only a hope.

---
⬅️ [Back to MySQL](../../README.md)
