# ➕ Add a node to an Oracle 19c RAC

Runbook for extending an Oracle 19c RAC cluster with one more node: pre-checks, Grid Infrastructure, database home and the new instance.

![Oracle](https://img.shields.io/badge/Oracle-19c_RAC-F80000?style=flat-square&logo=oracle&logoColor=white)
![Linux](https://img.shields.io/badge/Linux-OL%2FRHEL_7-FCC624?style=flat-square&logo=linux&logoColor=black)

Below, `<NODE1>` is an existing node and `<NEW_NODE>` is the server being added.

> ⚠️ Take a current backup of the database and the OCR (`ocrconfig -manualbackup`, as `root`) before changing cluster membership.

## ✅ Prepare the new server

- Same OS release, packages, kernel parameters, limits, users, groups and user IDs as the existing nodes.
- Public, private and virtual IPs in DNS or `/etc/hosts`, consistent on every node.
- The same shared disks visible with the same names and ownership.
- Time synchronised, and passwordless SSH between all nodes for `grid` and `oracle`.

## 🔎 Cluster pre-checks

```bash
# as grid, on <NODE1>
cluvfy comp peer -refnode <NODE1> -n <NEW_NODE> -verbose
cluvfy stage -pre nodeadd -n <NEW_NODE> -fixup -verbose > /tmp/cluvfy_pre_nodeadd.log
grep -Ei 'failed|PRV[FG]-' /tmp/cluvfy_pre_nodeadd.log
```

## 🧱 Extend the Grid Infrastructure

In 19c the Grid home is extended with `gridSetup.sh` from an existing node.

```bash
# as grid, on <NODE1>, with a working X display
cd $ORACLE_HOME        # the Grid home
./gridSetup.sh
```

Choose **Add more nodes to the cluster**, add `<NEW_NODE>` and its virtual host name, test SSH connectivity and install.

When prompted, run as `root` on `<NEW_NODE>` only:

```bash
<INVENTORY_DIR>/orainstRoot.sh
<GRID_HOME>/root.sh
```

```bash
# as grid
crsctl check cluster -all
crsctl stat res -t
olsnodes -n -s
```

## 💿 Extend the database home

```bash
# as oracle, on <NODE1>
cd $ORACLE_HOME/addnode
./addnode.sh -silent "CLUSTER_NEW_NODES={<NEW_NODE>}"
```

Then, as `root` on `<NEW_NODE>`:

```bash
<ORACLE_HOME>/root.sh
```

💡 The home is cloned from `<NODE1>`, so it carries that node's patch level. Confirm with `opatch lspatches` on both nodes.

## 🗄️ Check the disk groups

```bash
# as grid
srvctl status diskgroup -diskgroup DATA
srvctl status diskgroup -diskgroup FRA
# if one is not running on the new node:
# srvctl start diskgroup -diskgroup <DG_NAME> -node <NEW_NODE>
```

## 🛢️ Add the database instance

```bash
# as oracle, on <NODE1> (admin-managed database)
dbca -silent -addInstance \
     -gdbName <DB_UNIQUE_NAME> \
     -nodeName <NEW_NODE> \
     -instanceName <NEW_INSTANCE> \
     -sysDBAUserName sys
```

Leave the password off the command line so it does not end up in the shell history; enter it when asked.

For a policy-managed database, add the server to the server pool instead; instances are started automatically.

## 🏁 Post-checks

```bash
cluvfy stage -post nodeadd -n <NEW_NODE> -verbose > /tmp/cluvfy_post_nodeadd.log
srvctl config database -d <DB_UNIQUE_NAME>
srvctl status database -d <DB_UNIQUE_NAME>
```

```sql
SELECT inst_id, instance_name, host_name, status FROM gv$instance ORDER BY inst_id;
SELECT thread#, status, enabled FROM v$thread;
```

Finally, add the new instance to database services (`srvctl modify service`), to backup jobs and to monitoring. In a Data Guard setup, add standby redo logs for the new thread.

⬅️ [Back to Oracle Database](../README.md)
