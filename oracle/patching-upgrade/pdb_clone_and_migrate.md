# 🧬 Clone and migrate Oracle pluggable databases

Runbook for moving databases between Oracle 19c containers: remote PDB clone, non-CDB to PDB conversion, and unplug and plug with an XML manifest.

![Oracle](https://img.shields.io/badge/Oracle-19c-F80000?style=flat-square&logo=oracle&logoColor=white)

## 🧭 Which method

| | Method | Use it when | Source impact |
|---|---|---|---|
| 🔗 | Remote clone over a database link | The target can reach the source over SQL*Net | Stays open (see hot clone requirements) |
| 🔄 | Remote clone of a non-CDB | You are moving a non-CDB into multitenant | Stays open (see hot clone requirements) |
| 📦 | Unplug and plug | You can take an outage and move or share the files | PDB is closed and unplugged |

Placeholders: `<SOURCE_HOST>`, `<SOURCE_SERVICE>`, `<SOURCE_PDB>`, `<TARGET_PDB>`, `<LINK_PASSWORD>`, `<MANIFEST_DIR>`.

## ✅ Before you start

- Both sides need the same endianness, a compatible character set, and the target must be at the same or a higher release and patch level.
- A hot clone (source open read write) needs the source in `ARCHIVELOG` mode with local undo. Otherwise open the source read only.
- If TDE is used, the keystore must be open on both sides and the statements need the extra `KEYSTORE` clause.
- Take a backup of the source, and back up the new PDB as soon as it is open.

```sql
SELECT log_mode FROM v$database;
SELECT property_value FROM database_properties WHERE property_name = 'LOCAL_UNDO_ENABLED';
SELECT banner_full FROM v$version;
```

## 🔐 1. Create the cloning user on the source

For a CDB source, connect to the root and create a common user:

```sql
CREATE USER c##clone_user IDENTIFIED BY "<LINK_PASSWORD>" CONTAINER=ALL;
GRANT CREATE SESSION, CREATE PLUGGABLE DATABASE TO c##clone_user CONTAINER=ALL;
```

For a non-CDB source, create an ordinary user with the same two privileges and no `CONTAINER` clause.

> ⚠️ Use a strong, temporary password and drop this user when the move is finished.

## 🔗 2. Remote clone from the target

Connected to the target `CDB$ROOT`:

```sql
CREATE DATABASE LINK clone_link
  CONNECT TO c##clone_user IDENTIFIED BY "<LINK_PASSWORD>"
  USING '//<SOURCE_HOST>:1521/<SOURCE_SERVICE>';

SELECT * FROM dual@clone_link;

CREATE PLUGGABLE DATABASE <TARGET_PDB> FROM <SOURCE_PDB>@clone_link;

ALTER PLUGGABLE DATABASE <TARGET_PDB> OPEN INSTANCES=ALL;
ALTER PLUGGABLE DATABASE <TARGET_PDB> SAVE STATE INSTANCES=ALL;
```

💡 Without Oracle Managed Files, add `FILE_NAME_CONVERT=('<SOURCE_PATH>','<TARGET_PATH>')` to the create statement.

## 🔄 3. Non-CDB to PDB

Create the link as in section 2 with the ordinary user from section 1. The source name after `FROM` is `NON$CDB`. Run the conversion script before the first open:

```sql
CREATE PLUGGABLE DATABASE <TARGET_PDB> FROM NON$CDB@clone_link;

ALTER SESSION SET CONTAINER = <TARGET_PDB>;
@?/rdbms/admin/noncdb_to_pdb.sql

ALTER PLUGGABLE DATABASE OPEN;
ALTER SESSION SET CONTAINER = CDB$ROOT;
ALTER PLUGGABLE DATABASE <TARGET_PDB> SAVE STATE INSTANCES=ALL;
```

> ⚠️ `noncdb_to_pdb.sql` cannot be undone on that PDB. If it fails, drop the new PDB and clone again; the source is not touched.

## 📦 4. Unplug and plug

On the source container:

```sql
ALTER PLUGGABLE DATABASE <SOURCE_PDB> CLOSE IMMEDIATE INSTANCES=ALL;
ALTER PLUGGABLE DATABASE <SOURCE_PDB> UNPLUG INTO '<MANIFEST_DIR>/<SOURCE_PDB>.xml';

-- Removes the PDB from the source CDB but leaves its datafiles on disk.
-- Uncomment only after checking the manifest exists and you have a backup.
-- DROP PLUGGABLE DATABASE <SOURCE_PDB> KEEP DATAFILES;
```

On the target container, check compatibility first:

```sql
SET SERVEROUTPUT ON
DECLARE
  ok BOOLEAN;
BEGIN
  ok := DBMS_PDB.CHECK_PLUG_COMPATIBILITY(
          pdb_descr_file => '<MANIFEST_DIR>/<SOURCE_PDB>.xml',
          pdb_name       => '<TARGET_PDB>');
  DBMS_OUTPUT.PUT_LINE(CASE WHEN ok THEN 'COMPATIBLE' ELSE 'CHECK VIOLATIONS' END);
END;
/
```

Then plug it in. `COPY` keeps the original files as a fallback; `NOCOPY` uses them in place.

```sql
CREATE PLUGGABLE DATABASE <TARGET_PDB>
  USING '<MANIFEST_DIR>/<SOURCE_PDB>.xml'
  COPY;

ALTER PLUGGABLE DATABASE <TARGET_PDB> OPEN INSTANCES=ALL;
ALTER PLUGGABLE DATABASE <TARGET_PDB> SAVE STATE INSTANCES=ALL;
```

## 🚨 After the move

```sql
SELECT name, open_mode, restricted, total_size / 1024 / 1024 / 1024 AS size_gb
FROM   v$pdbs;

SELECT name, type, cause, message, action
FROM   pdb_plug_in_violations
WHERE  status <> 'RESOLVED';
```

- A PDB that opens `RESTRICTED` has a violation to fix; a SQL patch mismatch is solved with `$ORACLE_HOME/OPatch/datapatch -verbose`.
- Recompile with `@?/rdbms/admin/utlrp.sql`, check services, then take a backup.
- Drop the link on the target and the cloning user on the source:

```sql
-- DROP DATABASE LINK clone_link;   -- target
-- DROP USER c##clone_user;         -- source
```

⬅️ [Back to Oracle Database](../README.md)
