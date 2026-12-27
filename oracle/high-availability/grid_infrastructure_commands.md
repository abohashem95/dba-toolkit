# 🧭 Grid Infrastructure start, stop and check commands

A quick reference for stopping, starting and checking Oracle Clusterware, ASM, listeners and databases on RAC and Oracle Restart.

![Oracle](https://img.shields.io/badge/Oracle-19c-F80000?style=flat-square&logo=oracle&logoColor=white)
![Grid Infrastructure](https://img.shields.io/badge/Grid_Infrastructure-RAC_%7C_Restart-F80000?style=flat-square)

Replace the placeholders before use: `<GRID_HOME>` (for example the Grid Infrastructure home), `<DB_UNIQUE_NAME>`, `<INSTANCE_NAME>`, `<LISTENER_NAME>`.
Run `crsctl` stop/start commands as `root` (or the Grid owner where noted), `srvctl` as the Grid or database owner.

## 🧩 Which mode are you on?

| Mode | Stack | Stop / start with |
|---|---|---|
| Cluster (RAC) | Oracle Clusterware (`crs`) | `crsctl ... crs` / `crsctl ... cluster` |
| Single instance with ASM | Oracle Restart (`has`) | `crsctl ... has` |

## ⏹️ Stop

> ⚠️ Stopping the stack takes every database and listener on that node offline. Confirm the node, and in RAC check that the other nodes are healthy first.

```bash
# RAC: one node (as root)
<GRID_HOME>/bin/crsctl stop crs

# RAC: every node (as root, from any node)
<GRID_HOME>/bin/crsctl stop cluster -all

# Oracle Restart (as root)
<GRID_HOME>/bin/crsctl stop has
```

Add `-f` only when a normal stop hangs; it forces resources down and can interrupt running work.

## ▶️ Start

```bash
# RAC: one node
<GRID_HOME>/bin/crsctl start crs

# RAC: every node
<GRID_HOME>/bin/crsctl start cluster -all

# Oracle Restart
<GRID_HOME>/bin/crsctl start has
```

## ✅ Check

```bash
# Stack health
<GRID_HOME>/bin/crsctl check crs
<GRID_HOME>/bin/crsctl check cluster -all
<GRID_HOME>/bin/crsctl check has          # Oracle Restart

# All resources (use -init to include the lower-level stack resources)
<GRID_HOME>/bin/crsctl stat res -t
<GRID_HOME>/bin/crsctl stat res -t -init

# Background processes
ps -ef | grep -E "pmon|tnslsnr" | grep -v grep
```

## 🗄️ Databases and instances

```bash
srvctl status database -d <DB_UNIQUE_NAME>
srvctl start  database -d <DB_UNIQUE_NAME>
srvctl stop   database -d <DB_UNIQUE_NAME>

# One instance only (RAC)
srvctl stop  instance -d <DB_UNIQUE_NAME> -i <INSTANCE_NAME>
srvctl start instance -d <DB_UNIQUE_NAME> -i <INSTANCE_NAME>
```

> 💡 In Oracle 12c and later `srvctl` uses `-db` and `-instance`; the short `-d` and `-i` forms still work.

## 🔌 Listeners and SCAN

```bash
srvctl status listener -l <LISTENER_NAME>
srvctl stop   listener -l <LISTENER_NAME>
srvctl start  listener -l <LISTENER_NAME>

srvctl config scan
srvctl status scan
srvctl config scan_listener
srvctl status scan_listener
```

> 💡 Use `srvctl` rather than `lsnrctl` on a cluster, so Clusterware keeps its view of the listener state correct.

⬅️ [Back to Oracle](../../README.md)
