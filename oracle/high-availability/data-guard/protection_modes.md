# 🛡️ Change the Data Guard protection mode

How to move between Maximum Performance, Availability and Protection with the broker, verify the result and recover when the primary will not open.

![Oracle](https://img.shields.io/badge/Oracle-19c-F80000?style=flat-square&logo=oracle&logoColor=white)
![Data Guard](https://img.shields.io/badge/Data%20Guard-broker-green?style=flat-square)

## 🧭 Choose a mode

| Mode | Redo transport | Data loss | If no synchronized standby is left |
|---|---|---|---|
| Maximum Performance | ASYNC | Possible | Primary is not affected |
| Maximum Availability | SYNC or FASTSYNC | None while synchronized | Primary keeps running, unprotected |
| Maximum Protection | SYNC with AFFIRM | None | Primary shuts down |

> ⚠️ SYNC adds the network round trip to every commit. Measure latency before you change a busy system. Use Maximum Protection only with at least two standbys.

## 🧩 Prerequisites

- A working broker configuration: `SHOW CONFIGURATION` returns `SUCCESS`.
- Standby redo logs on the standby **and** on the primary (ready for a role change), one group more than the online groups per thread, same size.

```sql
SELECT thread#, group#, bytes / 1024 / 1024 AS size_mb FROM v$standby_log ORDER BY 1, 2;
```

## 🔁 Change the mode with DGMGRL

Set the transport on both databases first, so the mode still holds after a switchover.

```
dgmgrl /

EDIT DATABASE '<PRIMARY_DB>' SET PROPERTY LogXptMode='SYNC';
EDIT DATABASE '<STANDBY_DB>' SET PROPERTY LogXptMode='SYNC';
EDIT CONFIGURATION SET PROTECTION MODE AS MaxAvailability;
SHOW CONFIGURATION;
```

To go back, lower the mode first and the transport second.

```
EDIT CONFIGURATION SET PROTECTION MODE AS MaxPerformance;
EDIT DATABASE '<PRIMARY_DB>' SET PROPERTY LogXptMode='ASYNC';
EDIT DATABASE '<STANDBY_DB>' SET PROPERTY LogXptMode='ASYNC';
```

> 💡 You cannot jump from Maximum Performance straight to Maximum Protection. Go to Maximum Availability first and wait until the standby is synchronized.

## ✅ Verify

`PROTECTION_MODE` is what you asked for, `PROTECTION_LEVEL` is what you have right now. They should match.

```sql
-- primary
SELECT database_role, protection_mode, protection_level FROM v$database;
SELECT dest_id, status, transmit_mode, affirm, error FROM v$archive_dest WHERE target = 'STANDBY' AND status <> 'INACTIVE';

-- standby
SELECT name, value FROM v$dataguard_stats WHERE name IN ('transport lag', 'apply lag');
```

## 🚨 Primary will not open: ORA-16072

`ORA-16072: a minimum of one standby database destination is required` means the protection mode needs a standby destination that is not available or not configured. Lower the mode while mounted.

```sql
STARTUP MOUNT
ALTER DATABASE SET STANDBY DATABASE TO MAXIMIZE PERFORMANCE;
ALTER DATABASE OPEN;
```

Then fix the standby destination (service name, listener, password file, standby instance) before you raise the mode again.

If the broker afterwards reports `ORA-16629` (the database reports a different protection level), align the broker with the database:

```
EDIT CONFIGURATION SET PROTECTION MODE AS MaxPerformance;
```

⬅️ [Back to Oracle Database](../../README.md)
