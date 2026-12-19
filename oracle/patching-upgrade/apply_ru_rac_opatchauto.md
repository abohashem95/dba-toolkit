# 🩹 Apply a Grid Infrastructure Release Update on RAC with opatchauto

Runbook for patching a two-node Oracle 19c RAC (Grid Infrastructure and database homes) node by node with opatchauto.

![Oracle](https://img.shields.io/badge/Oracle-19c%20RAC-F80000?style=flat-square&logo=oracle&logoColor=white)

## 🧩 Scope

- Grid home owned by `grid`, database home owned by `oracle`, patching done as `root` with `opatchauto`, one node at a time (rolling).
- Placeholders: `<GRID_HOME>`, `<DB_HOME>`, `<STAGE_DIR>` (staging directory with enough free space), `<PATCH_ID>` (the GI Release Update number), `<NODE2>`.

> ⚠️ Take backups of the databases, the OCR and voting disk configuration and both homes before you start. Rehearse on a test cluster.

## ✅ 1. Update OPatch in both homes (every node)

Check the minimum OPatch version in the patch README, then:

```bash
su - grid
$ORACLE_HOME/OPatch/opatch version
su - oracle
$ORACLE_HOME/OPatch/opatch version
```

If a newer OPatch is needed, as `root` move the old directory aside, unzip the new one and fix the ownership:

```bash
mv <GRID_HOME>/OPatch <GRID_HOME>/OPatch_old
unzip <STAGE_DIR>/<OPATCH_ZIP> -d <GRID_HOME>
chown -R grid:oinstall <GRID_HOME>/OPatch
chmod -R 755 <GRID_HOME>/OPatch

mv <DB_HOME>/OPatch <DB_HOME>/OPatch_old
unzip <STAGE_DIR>/<OPATCH_ZIP> -d <DB_HOME>
chown -R oracle:oinstall <DB_HOME>/OPatch
chmod -R 755 <DB_HOME>/OPatch
```

Copy the zip to the other node and repeat there.

## 📋 2. Record the current patch level

```bash
su - grid
$ORACLE_HOME/OPatch/opatch lspatches
su - oracle
$ORACLE_HOME/OPatch/opatch lspatches
```

## 📦 3. Stage and unzip the patch

```bash
su - root
mkdir -p <STAGE_DIR>/patch
chown -R grid:oinstall <STAGE_DIR>/patch
chmod -R 775 <STAGE_DIR>/patch

su - grid
cd <STAGE_DIR>/patch
unzip <STAGE_DIR>/<PATCH_ZIP>
```

## 🔎 4. Pre-checks

Conflict check for every sub-patch folder inside `<PATCH_ID>`, as `grid` (and the database-home sub-patches as `oracle`):

```bash
$ORACLE_HOME/OPatch/opatch prereq CheckConflictAgainstOHWithDetail -phBaseDir <STAGE_DIR>/patch/<PATCH_ID>/<SUB_PATCH_ID>
```

Space check, using a file that lists the sub-patch folders for that home:

```bash
$ORACLE_HOME/OPatch/opatch prereq CheckSystemSpace -phBaseFile /tmp/patch_list_gihome.txt
```

Analyze with opatchauto (as `root`, run from a directory other than root's home) and run the cluster pre-patch check as `grid`:

```bash
su - root
cd /
<GRID_HOME>/OPatch/opatchauto apply <STAGE_DIR>/patch/<PATCH_ID> -analyze

su - grid
cluvfy stage -pre patch
```

> 💡 `cluvfy` often reports octal permission warnings that can be ignored after you review them.

## 🚀 5. Apply, one node at a time

As `root` on node 1:

```bash
# Grid home and all RAC database homes of the same version
<GRID_HOME>/OPatch/opatchauto apply <STAGE_DIR>/patch/<PATCH_ID>

# or only the Grid home
<GRID_HOME>/OPatch/opatchauto apply <STAGE_DIR>/patch/<PATCH_ID> -oh <GRID_HOME>

# or only a database home
<DB_HOME>/OPatch/opatchauto apply <STAGE_DIR>/patch/<PATCH_ID> -oh <DB_HOME>
```

If the session drops, continue with:

```bash
<GRID_HOME>/OPatch/opatchauto resume
```

When node 1 is finished and the cluster is healthy, copy the staged patch to `<NODE2>`, fix ownership, and repeat the same command as `root` there.

## 🚨 6. Known issues and fixes

| Symptom | What helped |
|---|---|
| `OPATCHAUTO-72030` cannot execute in rolling mode, CRS home is shared | `export OPATCH_NO_FUSER=true` before running opatchauto (My Oracle Support note 1581604.1) |
| `OPATCHAUTO-72149` permission change failed | Run opatchauto from a directory other than root's home, for example `/` |
| `TFA-00051` Trace File Analyzer is not running | Install or start Autonomous Health Framework as `root` (note 2550798.1) |
| `CLSRSC-180` error running `pstree` | A missing `pstree` binary on the OS; install the OS package (note 2798916.1) |
| `fuser` not found on the OS | Install the OS package that provides it rather than faking the binary |

## 🔎 7. Verify

```bash
su - grid
cluvfy stage -post patch
crsctl query crs releasepatch
$ORACLE_HOME/OPatch/opatch lsinventory | grep "Patch description"
```

As `oracle`, in each database, confirm the SQL patch status:

```sql
SET LINESIZE 240
SELECT patch_id, source_version, target_version, status, action, action_time
  FROM dba_registry_sqlpatch
 ORDER BY action_time;
```

If an instance was down while patching, start it and run `$ORACLE_HOME/OPatch/datapatch -verbose` from one node.

⬅️ [Back to Oracle Database](../README.md)
