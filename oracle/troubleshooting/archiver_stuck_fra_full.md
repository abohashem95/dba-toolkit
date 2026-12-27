# 🚨 Database will not open: recovery area is full

How to recover from a full Fast Recovery Area that causes a hung database or ORA-03113 at startup, without deleting archived logs from the operating system.

![Oracle](https://img.shields.io/badge/Oracle-12c%20%7C%2019c-F80000?style=flat-square&logo=oracle&logoColor=white)
![RMAN](https://img.shields.io/badge/RMAN-archivelog-blue?style=flat-square)

> ⚠️ Do not remove archived logs with `rm` or `asmcmd rm`. You can break the recovery chain, and the database still counts the space as used until RMAN is told.

## 🧭 Confirm the cause

`ORA-03113` only says that the server process ended. Read the alert log before you act.

```bash
adrci exec="set home diag/rdbms/<DB_UNIQUE_NAME>/<ORACLE_SID>; show alert -tail 100"
```

This guide applies when you see messages such as `ORA-19815`, `ORA-19809`, `ORA-19804`, `ORA-16038` or `ORA-00257`.

```sql
STARTUP MOUNT

SELECT name,
       ROUND(space_limit / POWER(1024, 3), 1)       AS limit_gb,
       ROUND(space_used / POWER(1024, 3), 1)        AS used_gb,
       ROUND(space_reclaimable / POWER(1024, 3), 1) AS reclaimable_gb
FROM   v$recovery_file_dest;

SELECT file_type, percent_space_used FROM v$recovery_area_usage;
```

## 🧩 Fix 1: give the recovery area more room

The fastest and safest option when the disk group or file system has free space.

```sql
ALTER SYSTEM SET db_recovery_file_dest_size = <NEW_SIZE> SCOPE=BOTH;
ALTER DATABASE OPEN;
```

Then take an archived log backup, so the problem does not come back within hours.

## 💾 Fix 2: back up the archived logs, then let RMAN delete them

Write the backup **outside** the full recovery area.

```
rman target /

BACKUP DEVICE TYPE DISK FORMAT '<BACKUP_DIR>/arch_%U' ARCHIVELOG ALL DELETE ALL INPUT;
ALTER DATABASE OPEN;
```

## ⚠️ Last resort: delete without a backup

Only when there is no backup destination at all, and you accept losing point-in-time recovery across the deleted logs.

```
-- DELETE ARCHIVELOG ALL COMPLETED BEFORE 'SYSDATE-1';
-- ALTER DATABASE OPEN;
-- BACKUP DATABASE PLUS ARCHIVELOG;   -- mandatory: starts a new recovery chain
```

> 💡 With Data Guard, set `CONFIGURE ARCHIVELOG DELETION POLICY TO APPLIED ON ALL STANDBY;` and do not use `FORCE`, or the standby may need to be rebuilt.

## 🗂️ Files already removed by hand

Bring the RMAN repository back in line with what is really on disk.

```
CROSSCHECK ARCHIVELOG ALL;
DELETE EXPIRED ARCHIVELOG ALL;
BACKUP DATABASE PLUS ARCHIVELOG;
```

## ✅ Stop it from happening again

- Alert on real usage (used minus reclaimable) at 80%: see [fra_usage.sql](../storage/fra_usage.sql).
- Schedule archived log backup and cleanup: see [archivelog_cleanup.sh](../maintenance/archivelog_cleanup.sh).
- If flashback logs are the large part, review `db_flashback_retention_target` and old guaranteed restore points in `v$restore_point`.

⬅️ [Back to Oracle Database](../README.md)
