# 🧱 Install a three-node MariaDB Galera cluster

Step-by-step setup of a MariaDB Galera cluster on RHEL-compatible Linux, including restart after a full outage.

![MariaDB](https://img.shields.io/badge/MariaDB-10.6%2B-003545?style=flat-square&logo=mariadb&logoColor=white) ![RHEL](https://img.shields.io/badge/RHEL-8%20%7C%209-EE0000?style=flat-square&logo=redhat&logoColor=white)

## 🧭 Plan

| Item | Value used below |
|---|---|
| Data nodes | `<NODE1>`, `<NODE2>`, `<NODE3>` (odd number, so a majority always exists) |
| Cluster name | `<CLUSTER_NAME>` |
| Data directory | `/var/lib/mysql` (default) |
| Client port | 3306/tcp |
| Group communication | 4567/tcp and 4567/udp |
| Incremental state transfer (IST) | 4568/tcp |
| Full state transfer (SST) | 4444/tcp |

## 🔧 Prepare every node

Use a separate disk or LVM volume for the data directory, and make sure all nodes resolve each other by name.

Kernel settings, in `/etc/sysctl.d/90-galera.conf`:

```ini
vm.swappiness = 1
net.core.somaxconn = 4096
net.ipv4.tcp_max_syn_backlog = 8192
net.core.rmem_max = 16777216
net.core.wmem_max = 16777216
net.ipv4.tcp_rmem = 4096 87380 16777216
net.ipv4.tcp_wmem = 4096 65536 16777216
```

```bash
sysctl --system
```

Open the cluster ports instead of switching the firewall off:

```bash
firewall-cmd --permanent --add-port={3306,4567,4568,4444}/tcp --add-port=4567/udp
firewall-cmd --reload
```

If SELinux blocks Galera, make only the database domain permissive while you build a policy, rather than disabling SELinux:

```bash
dnf install -y policycoreutils-python-utils
semanage permissive -a mysqld_t
```

## 📦 Install the packages

`/etc/yum.repos.d/mariadb.repo` (change 11.4 to the long-term release you support):

```ini
[mariadb]
name = MariaDB
baseurl = https://rpm.mariadb.org/11.4/rhel/$releasever/$basearch
gpgkey = https://rpm.mariadb.org/RPM-GPG-KEY-MariaDB
module_hotfixes = 1
gpgcheck = 1
```

```bash
dnf install -y MariaDB-server MariaDB-client MariaDB-backup galera-4
systemctl enable mariadb
```

`MariaDB-backup` is needed on every node for the state transfer method used here.

## ⚙️ Configure

`/etc/my.cnf.d/60-galera.cnf`, the same on every node except the two `wsrep_node_*` lines:

```ini
[mariadb]
binlog_format                  = ROW
default_storage_engine         = InnoDB
innodb_autoinc_lock_mode       = 2
# Durability comes from the other nodes; use 1 if you cannot lose a second of commits
# when all nodes fail together.
innodb_flush_log_at_trx_commit = 2
# About 60-70% of RAM on a dedicated server
innodb_buffer_pool_size        = <BUFFER_POOL_SIZE>
bind_address                   = <NODE_ADDRESS>

wsrep_on                       = ON
wsrep_provider                 = /usr/lib64/galera-4/libgalera_smm.so
wsrep_cluster_name             = <CLUSTER_NAME>
wsrep_cluster_address          = gcomm://<NODE1>,<NODE2>,<NODE3>
wsrep_node_name                = <NODE_NAME>
wsrep_node_address             = <NODE_ADDRESS>
wsrep_slave_threads            = 4
# A larger gcache lets a returning node catch up by IST instead of a full SST
wsrep_provider_options         = "gcache.size=2G"
wsrep_sst_method               = mariabackup
wsrep_sst_auth                 = mysql:
```

💡 `mariabackup` keeps the donor available during a full state transfer. `rsync` is simpler but blocks the donor.

## 🚀 Start the cluster

On the **first node only**:

```bash
galera_new_cluster
```

Create the state transfer account. It authenticates through the operating system user, so no password is stored in the configuration:

```sql
CREATE USER 'mysql'@'localhost' IDENTIFIED VIA unix_socket;
GRANT RELOAD, PROCESS, LOCK TABLES, BINLOG MONITOR ON *.* TO 'mysql'@'localhost';
```

Then on the other nodes, one at a time:

```bash
systemctl start mariadb
```

Finally, secure the installation once (the account changes replicate to all nodes):

```bash
mariadb-secure-installation
```

## ✅ Verify

```sql
SHOW GLOBAL STATUS WHERE Variable_name IN
  ('wsrep_cluster_size', 'wsrep_cluster_status', 'wsrep_local_state_comment',
   'wsrep_connected', 'wsrep_ready');
```

Expected: size `3`, status `Primary`, state `Synced`, connected `ON`, ready `ON`.

## 🗳️ Optional: arbitrator for a two-node design

With only two data nodes, run the Galera arbitrator (`garbd`, shipped in the `galera-4` package) on a third host. It votes but stores no data.

`/etc/sysconfig/garb`:

```bash
GALERA_NODES="<NODE1>:4567,<NODE2>:4567"
GALERA_GROUP="<CLUSTER_NAME>"
LOG_FILE="/var/log/garb.log"
```

```bash
touch /var/log/garb.log
chown nobody:nobody /var/log/garb.log
systemctl enable --now garb
```

## 🚨 Restart after a full outage

> ⚠️ Bootstrap **one** node only, and only the most advanced one. Bootstrapping the wrong node loses transactions; bootstrapping two creates two separate clusters.

1. Make sure MariaDB is stopped on **all** nodes.
2. On each node, read the saved state:

   ```bash
   cat /var/lib/mysql/grastate.dat
   ```

3. If a node shows `safe_to_bootstrap: 1`, it left the cluster last: start from it.
4. If `seqno` is `-1` everywhere (crash), recover the real position on each node and compare the number after the colon:

   ```bash
   galera_recovery
   ```

5. On the node with the highest `seqno`, set `safe_to_bootstrap: 1` in `grastate.dat`, then run `galera_new_cluster`.
6. Start the other nodes with `systemctl start mariadb`, one at a time, and run the verify query.

## 💡 Using MySQL with the wsrep patch instead

The plan, ports and recovery logic are the same. Packages come from the Galera Cluster repository, the service is `mysqld`, the first node is started with `mysqld_bootstrap`, and the position is recovered with `mysqld --wsrep-recover`. `mariabackup` is not available there: use `clone` or `xtrabackup-v2` as the state transfer method, as supported by your build.

---
⬅️ [Back to MySQL](../../README.md)
