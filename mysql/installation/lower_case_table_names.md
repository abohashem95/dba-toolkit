# 🔤 MySQL 8.0 lower_case_table_names: set it once, at initialisation

How to run MySQL 8.0 with case-insensitive table names on Linux, and why it can only be chosen when the data directory is created.

![MySQL](https://img.shields.io/badge/MySQL-8.0-4479A1?style=flat-square&logo=mysql&logoColor=white) ![Linux](https://img.shields.io/badge/Linux-RHEL%20%7C%20Ubuntu-FCC624?style=flat-square&logo=linux&logoColor=black)

## 🧭 Why this matters

On Linux table names are case-sensitive by default (`lower_case_table_names=0`). Applications built on Windows often use mixed-case names and break after a move to Linux. Setting the value to `1` stores names in lower case and compares them case-insensitively.

In MySQL 8.0 the server refuses to start if the value in `my.cnf` differs from the value the data directory was initialised with. You cannot flip it on an existing instance, so decide before the first start.

## ✅ Before you start

- Check the current value: `SHOW VARIABLES LIKE 'lower_case%';`
- If the instance already holds data, take a logical backup first and plan a reload. Do not edit the setting and restart.
- Make sure no two existing tables differ only by case, otherwise they collide after the reload.

## 🛠️ Procedure for a NEW, empty instance

> ⚠️ The `rm` step deletes everything in the data directory. Run it only on a server that has no data you need, and only after checking the path twice.

1. Stop the service.

```bash
systemctl stop mysqld
```

2. Empty the data directory (new installs only). Replace `<DATADIR>` with the value of `datadir` from your `my.cnf`.

```bash
# rm -rf <DATADIR>/*
chown mysql:mysql <DATADIR>
chmod 700 <DATADIR>
```

3. Put the setting in `my.cnf` under `[mysqld]`.

```ini
[mysqld]
lower_case_table_names = 1
```

4. Initialise with the same value on the command line, then start the service.

```bash
mysqld --defaults-file=/etc/my.cnf --initialize --lower_case_table_names=1 --user=mysql --console
systemctl start mysqld
```

5. Read the temporary root password from the error log, log in and change it. Type the new password at the prompt, never on the command line.

```bash
grep 'temporary password' <ERROR_LOG>
mysql -u root -p
```

```sql
ALTER USER 'root'@'localhost' IDENTIFIED BY '<NEW_PASSWORD>';
```

6. Harden the instance with `mysql_secure_installation`: answer yes to removing anonymous users, disallowing remote root login and removing the test database, unless you have a documented reason not to.

## 🔎 Verify

```sql
SHOW VARIABLES LIKE 'lower_case_%';
```

Expected: `lower_case_table_names = 1`. `lower_case_file_system` reports `OFF` on a normal Linux file system, which is correct.

## 💡 Tips

- `lower_case_table_names = 2` is for case-insensitive file systems (macOS); do not use it on Linux.
- Replicas and cluster nodes must use the same value as the source.
- Logical dumps taken with the old setting restore cleanly once the names are unique after lower-casing.

---
⬅️ [Back to MySQL](../README.md)
