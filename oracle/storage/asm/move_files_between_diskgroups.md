# 🚚 Move database files between ASM disk groups

How to move datafiles, tempfiles and the password file from one ASM disk group to another.

![Oracle](https://img.shields.io/badge/Oracle-19c-F80000?style=flat-square&logo=oracle&logoColor=white)
![ASM](https://img.shields.io/badge/Storage-ASM-555555?style=flat-square)

Typical use: files were created by mistake in the OCR / voting disk group and belong in the data disk group.

## ✅ Before you start

- Take a valid RMAN backup.
- Check that the target disk group has enough free space ([asm_diskgroup_space.sql](asm_diskgroup_space.sql)). Each file exists twice while it is being moved.
- In a multitenant database, connect to the container that owns the file.
- With Data Guard, a datafile move on the primary is not replayed on the standby. Plan the standby separately.

## 🔎 Find the files

```sql
SELECT con_id, file#, name FROM v$datafile ORDER BY con_id, file#;
SELECT con_id, file#, name FROM v$tempfile ORDER BY con_id, file#;
SELECT file_name, format, is_asm, con_id FROM v$passwordfile_info;
```

## 📦 Datafiles (online move)

Since 12c a datafile can be moved while it is online, including `SYSTEM`, `SYSAUX` and undo. No offline, `RMAN COPY`, rename and recover sequence is needed.

```sql
ALTER DATABASE MOVE DATAFILE '+<OLD_DG>/<DB_UNIQUE_NAME>/DATAFILE/<FILE_NAME>' TO '+<NEW_DG>';
```

Generate one statement per file in the old disk group, review them, then run them one at a time:

```sql
SELECT 'ALTER DATABASE MOVE DATAFILE ''' || name || ''' TO ''+<NEW_DG>'';' AS cmd
  FROM v$datafile
 WHERE name LIKE '+<OLD_DG>/%'
 ORDER BY file#;
```

Follow the progress from another session:

```sql
SELECT sid, opname, ROUND(sofar / NULLIF(totalwork, 0) * 100, 1) AS pct_done
  FROM v$session_longops
 WHERE opname LIKE 'Online data file move%'
   AND sofar < totalwork;
```

> 💡 Add `KEEP` to the statement to leave the source file in place. Without it the old file is removed after a successful move.

## 🌡️ Tempfiles

Tempfiles cannot be moved this way. Add a new one, then drop the old one:

```sql
ALTER TABLESPACE <TEMP_TS> ADD TEMPFILE '+<NEW_DG>' SIZE <SIZE> AUTOEXTEND ON MAXSIZE <MAX_SIZE>;
```

> ⚠️ The next statement deletes the old tempfile. Run it only after the new one exists and no session is using the old one.

```sql
-- ALTER TABLESPACE <TEMP_TS> DROP TEMPFILE '+<OLD_DG>/<DB_UNIQUE_NAME>/TEMPFILE/<FILE_NAME>';
```

## 🔐 Password file

Copy it as the Grid Infrastructure owner:

```bash
asmcmd pwcopy +<OLD_DG>/<DB_UNIQUE_NAME>/PASSWORD/<PWFILE_NAME> +<NEW_DG>/<DB_UNIQUE_NAME>/PASSWORD/orapw<DB_UNIQUE_NAME>
```

Then point the clusterware resource at the new copy, as the database owner:

```bash
srvctl modify database -db <DB_UNIQUE_NAME> -pwfile +<NEW_DG>/<DB_UNIQUE_NAME>/PASSWORD/orapw<DB_UNIQUE_NAME>
srvctl config database -db <DB_UNIQUE_NAME>
```

Keep the old password file until every instance has been restarted and remote `SYSDBA` logins have been tested.

## 🧭 Verify

```sql
SELECT name FROM v$datafile WHERE name LIKE '+<OLD_DG>/%';
SELECT name FROM v$tempfile WHERE name LIKE '+<OLD_DG>/%';
SELECT file_name FROM v$passwordfile_info;
```

The first two queries should return no rows. Control files, online redo logs and the spfile are not covered here: check them before dropping anything from the old disk group (for redo logs see [resize_redo_logs.sql](../../maintenance/resize_redo_logs.sql)).

⬅️ [Back to Oracle Database](../../README.md)
