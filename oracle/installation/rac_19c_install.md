# 🏗️ Install Oracle 19c RAC (Grid Infrastructure and database)

Runbook for building a two-node Oracle 19c RAC on prepared Linux servers, from the cluster pre-check to the first database.

![Oracle](https://img.shields.io/badge/Oracle-19c_RAC-F80000?style=flat-square&logo=oracle&logoColor=white)
![Linux](https://img.shields.io/badge/Linux-OL%2FRHEL_7-FCC624?style=flat-square&logo=linux&logoColor=black)

## 🧩 Placeholders

| Placeholder | Meaning | Example layout |
|---|---|---|
| `<NODE1>`, `<NODE2>` | cluster node host names | |
| `<CLUSTER_NAME>`, `<SCAN_NAME>` | cluster name and SCAN DNS name | |
| `<GRID_HOME>` | Grid Infrastructure home | `/u01/app/19.3.0/grid` |
| `<GRID_BASE>` | Grid owner Oracle base | `/u01/app/grid` |
| `<ORACLE_HOME>` | database home | `/u01/app/oracle/product/19.3.0/dbhome_1` |
| `<INVENTORY_DIR>` | central inventory | `/u01/app/oraInventory` |

## ✅ Before you start

- OS users, groups, kernel parameters and limits are set on both nodes.
- Public, private and virtual IPs resolve, and the SCAN name resolves in DNS (three addresses recommended).
- Time is synchronised with chrony or NTP on both nodes.
- Shared disks are visible with the same names and ownership on both nodes.
- Passwordless SSH works between the nodes for the `grid` and `oracle` users (the installer can also set it up).

## 📦 Unpack Grid Infrastructure into its home

19c is image based: unzip directly into the final home, on the first node only. The installer copies it to the other node.

```bash
# as grid, on <NODE1>
unzip -q <STAGE_DIR>/LINUX.X64_193000_grid_home.zip -d <GRID_HOME>
```

## 🔎 Cluster pre-check

```bash
# as grid
cd <GRID_HOME>
./runcluvfy.sh stage -pre crsinst -n <NODE1>,<NODE2> -fixup -verbose > /tmp/cluvfy_pre_crsinst.log
grep -Ei 'failed|PRV[FG]-' /tmp/cluvfy_pre_crsinst.log
```

Fix every failure you understand before going on. Ignoring all warnings in the installer only moves the problem to `root.sh`.

## 🧱 Install the Grid Infrastructure

```bash
# as grid, with a working X display
cd <GRID_HOME>
./gridSetup.sh
# to install a Release Update at the same time:
# ./gridSetup.sh -applyRU <RU_PATCH_DIR>
```

Key choices in the wizard:

1. Configure Oracle Grid Infrastructure for a new cluster, standalone cluster.
2. Set `<CLUSTER_NAME>`, `<SCAN_NAME>` and the SCAN port.
3. Add `<NODE2>` with its virtual host name, then test SSH connectivity.
4. Mark each network as public, ASM and private, or unused.
5. Use Flex ASM, point the discovery path at your shared disks and create the OCR / voting disk group. Use `NORMAL` or `HIGH` redundancy unless the storage array already mirrors.
6. Set `<GRID_BASE>` and `<INVENTORY_DIR>`.

When prompted, run the root scripts as `root`. Finish **each script on `<NODE1>` before starting it on `<NODE2>`**.

```bash
<INVENTORY_DIR>/orainstRoot.sh
<GRID_HOME>/root.sh
```

Then click OK and let the configuration assistants finish.

## 🩺 Verify the cluster

```bash
# as grid
crsctl check cluster -all
crsctl stat res -t
olsnodes -n -s
```

## 🗄️ Create the data and recovery disk groups

```bash
# as grid
asmca -silent -createDiskGroup -diskGroupName DATA \
      -diskList '<DATA_DISK1>,<DATA_DISK2>' -redundancy EXTERNAL
asmca -silent -createDiskGroup -diskGroupName FRA \
      -diskList '<FRA_DISK1>,<FRA_DISK2>' -redundancy EXTERNAL
```

> ⚠️ `EXTERNAL` redundancy assumes the storage protects the data. Also check that each disk is really a free candidate before adding it.

## 💿 Install the database software

```bash
# as oracle, on <NODE1>
mkdir -p <ORACLE_HOME>
unzip -q <STAGE_DIR>/LINUX.X64_193000_db_home.zip -d <ORACLE_HOME>
cd <ORACLE_HOME>
./runInstaller
```

Choose **set up software only**, Real Application Clusters installation, both nodes, and the edition you are licensed for. Run `<ORACLE_HOME>/root.sh` as `root` on each node when asked.

## 🛢️ Create the database

Run `dbca` as `oracle`: advanced configuration, admin-managed RAC on both nodes, ASM storage on `+DATA`, recovery area on `+FRA`, archivelog mode enabled. Decide deliberately between a multitenant and a non-CDB database: non-CDB is deprecated and not available after 19c.

💡 For a repeatable, scripted build use `dbca -silent`.

## 🏁 Post-checks

```bash
srvctl config database -d <DB_UNIQUE_NAME>
srvctl status database -d <DB_UNIQUE_NAME>
```

```sql
SELECT inst_id, instance_name, host_name, status FROM gv$instance;
SELECT group_number, name, state, type FROM v$asm_diskgroup;
SELECT log_mode FROM v$database;
```

Finish by applying the latest Release Update, configuring backups and testing a node reboot.

⬅️ [Back to Oracle Database](../README.md)
