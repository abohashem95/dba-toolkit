# 🛡️ Build a physical standby with RMAN backup and restore

Step-by-step runbook to seed a physical standby database from an RMAN backup of the primary, with datafile relocation and standby redo logs.

![Oracle](https://img.shields.io/badge/Oracle-19c-F80000?style=flat-square&logo=oracle&logoColor=white)
![RMAN](https://img.shields.io/badge/RMAN-restore-blue?style=flat-square)
![Data Guard](https://img.shields.io/badge/Data%20Guard-physical%20standby-green?style=flat-square)

> ⚠️ Run on a test pair first. Placeholders in `<ANGLE_BRACKETS>` must be replaced. Tested pattern on 19c; adapt paths and channel count to your hardware.

## 🧩 Prerequisites

- Primary in ARCHIVELOG mode, standby host with the same Oracle home version and patch level.
- Standby instance started `NOMOUNT` with a minimal init file and a password file copied from the primary.
- Backup pieces reachable from the standby host (copy or shared mount) at `<BACKUP_DIR>`.

## 📸 Step 1: back up the primary

Record the SCN first, so the archived logs can be restored from the right point.

```sql
-- sqlplus / as sysdba
ALTER SYSTEM ARCHIVE LOG CURRENT;
SELECT current_scn FROM v$database;   -- note it as <SCN>
```

```bash
rman target / 2>&1 | tee backup_$(date +%y%m%d_%H%M%S).log
```

```
run {
  allocate channel ch01 device type disk;
  allocate channel ch02 device type disk;
  allocate channel ch03 device type disk;
  allocate channel ch04 device type disk;
  backup filesperset 1 database format '<BACKUP_DIR>/df_%U';
  sql 'alter system archive log current';
  backup archivelog from scn <SCN> format '<BACKUP_DIR>/arch_%U';
  backup current controlfile for standby format '<BACKUP_DIR>/ctrl_sty_%U';
}
```

## 🗂️ Step 2: generate the file relocation statements

On the standby (mounted after the controlfile restore) generate the `SET NEWNAME` lines, then paste them into the restore block.

```sql
SET PAGES 0 LINES 200 TRIMSPOOL ON
SELECT 'SET NEWNAME FOR DATAFILE ' || file# || ' TO ''<DATAFILE_DIR>/%U'';' FROM v$datafile ORDER BY file#;
SELECT 'SET NEWNAME FOR TEMPFILE ' || file# || ' TO ''<TEMPFILE_DIR>/%U'';' FROM v$tempfile ORDER BY file#;
```

## 🔁 Step 3: restore the standby controlfile and catalog the backup

```
RMAN> restore standby controlfile from '<BACKUP_DIR>/<CONTROLFILE_PIECE>';
```

```sql
SQL> ALTER DATABASE MOUNT;
```

```
RMAN> crosscheck backup;
RMAN> crosscheck archivelog all;
RMAN> catalog start with '<BACKUP_DIR>';
```

> 💡 Delete expired entries (`delete expired backup;`) only after you have read the crosscheck output.

## 💾 Step 4: restore the database to the new locations

```
run {
  allocate channel ch01 device type disk;
  allocate channel ch02 device type disk;
  allocate channel ch03 device type disk;
  allocate channel ch04 device type disk;
  -- paste the SET NEWNAME lines from step 2 here
  restore database;
  restore archivelog from scn <SCN>;
  switch datafile all;
  switch tempfile all;
}
```

## 📝 Step 5: standby redo logs

Create one more standby redo log group than the online redo log groups, with the same size as the online logs.

```sql
-- Clear the online redo groups on the standby if they carry old locations
-- ALTER DATABASE CLEAR LOGFILE GROUP <GROUP_NO>;

ALTER DATABASE ADD STANDBY LOGFILE GROUP <N1> ('<REDO_DIR>/standbyredo01.log') SIZE <SIZE>M;
ALTER DATABASE ADD STANDBY LOGFILE GROUP <N2> ('<REDO_DIR>/standbyredo02.log') SIZE <SIZE>M;
ALTER DATABASE ADD STANDBY LOGFILE GROUP <N3> ('<REDO_DIR>/standbyredo03.log') SIZE <SIZE>M;
ALTER DATABASE ADD STANDBY LOGFILE GROUP <N4> ('<REDO_DIR>/standbyredo04.log') SIZE <SIZE>M;
```

## ✅ Step 6: start redo apply and verify

```sql
ALTER DATABASE RECOVER MANAGED STANDBY DATABASE USING CURRENT LOGFILE DISCONNECT FROM SESSION;

SELECT process, status, thread#, sequence# FROM v$managed_standby;
SELECT name, value FROM v$dataguard_stats WHERE name IN ('transport lag','apply lag');
```

⬅️ [Back to Oracle Database](../../README.md)