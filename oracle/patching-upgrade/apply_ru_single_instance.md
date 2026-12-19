# 🩹 Apply an Oracle 19c Release Update (single instance)

Step-by-step runbook for applying a Release Update to a single-instance Oracle 19c home on Linux with OPatch and datapatch.

![Oracle](https://img.shields.io/badge/Oracle-19c-F80000?style=flat-square&logo=oracle&logoColor=white)
![Linux](https://img.shields.io/badge/Linux-RHEL%208-FCC624?style=flat-square&logo=linux&logoColor=black)

## 🧩 Scope

- Single-instance database home, patched in place (database and listener are down during the apply).
- Placeholders: `<PATCH_ID>` is the Release Update patch number, `<STAGE_DIR>` is the staging directory, `<OPATCH_ZIP>` is the OPatch zip downloaded from My Oracle Support (note 6880880), `<PATCH_ZIP>` is the Release Update zip.

> ⚠️ Take a full backup of the database and a copy of `$ORACLE_HOME` before you start. Test the whole procedure on a non-production copy first.

## ✅ 1. Check and refresh OPatch

Read the patch README for the minimum OPatch version, then compare it with what is installed:

```bash
su - oracle
$ORACLE_HOME/OPatch/opatch version
```

If it is too old, replace OPatch (keep the old copy until the patch is applied):

```bash
cd $ORACLE_HOME
mv OPatch OPatch.old
unzip <STAGE_DIR>/<OPATCH_ZIP> -d $ORACLE_HOME
$ORACLE_HOME/OPatch/opatch version
```

## 📋 2. Record the current patch level

```bash
$ORACLE_HOME/OPatch/opatch lspatches
$ORACLE_HOME/OPatch/opatch lsinventory | grep "Patch description"
```

## 📦 3. Unzip and run the pre-checks

```bash
mkdir -p <STAGE_DIR>/patch
cd <STAGE_DIR>/patch
unzip <STAGE_DIR>/<PATCH_ZIP>
cd <PATCH_ID>

# conflicts with patches already in the home
$ORACLE_HOME/OPatch/opatch prereq CheckConflictAgainstOHWithDetail -ph ./

# free space in the home
$ORACLE_HOME/OPatch/opatch prereq CheckSystemSpace -ph ./

# one-off patch conflict analysis (changes nothing)
$ORACLE_HOME/OPatch/opatch apply -analyze
```

Do not continue until all three finish without errors.

## 🚀 4. Apply the patch

Stop everything that uses the home first (database, listener, any agent), then:

```bash
sqlplus / as sysdba <<< "shutdown immediate"
lsnrctl stop

cd <STAGE_DIR>/patch/<PATCH_ID>
$ORACLE_HOME/OPatch/opatch apply

lsnrctl start
sqlplus / as sysdba <<< "startup"
```

## 🔧 5. Apply the SQL part with datapatch

OPatch only patches the binaries. The database must be open for the SQL changes:

```bash
cd $ORACLE_HOME/OPatch
./datapatch -verbose
```

> 💡 If OPatch prints "The database instance is not running. SQL changes, if any, will not be applied", start the instance and run datapatch again.

## 🔎 6. Verify

```bash
$ORACLE_HOME/OPatch/opatch lsinventory | grep "Patch description"
```

```sql
SET LINESIZE 240
COL action_time FOR A28
COL action      FOR A8
COL status      FOR A10
SELECT patch_id, source_version, target_version, status, action, action_time
  FROM dba_registry_sqlpatch
 ORDER BY action_time;

SET SERVEROUTPUT ON
EXEC dbms_qopatch.get_sqlpatch_status;
```

The new patch must show `SUCCESS`.

## 💡 Notes

- Keep `OPatch.old` and the staged patch until the next maintenance window, then clean up.
- To roll back, use `opatch rollback -id <PATCH_ID>` followed by `datapatch -verbose`.
- For a clustered environment see the RAC runbook in this folder.

⬅️ [Back to Oracle Database](../README.md)
