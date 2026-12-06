# 🍃 MongoDB replica set installation on RHEL

Install MongoDB Community on RHEL-compatible Linux, put the data on its own LVM volume, and build a secured replica set.

![MongoDB](https://img.shields.io/badge/MongoDB-6.0%20%7C%208.0-47A248?style=flat-square&logo=mongodb&logoColor=white)
![RHEL](https://img.shields.io/badge/RHEL%20%2F%20Rocky-8%20%7C%209-EE0000?style=flat-square&logo=redhat&logoColor=white)

> ⚠️ The layout comes from a MongoDB 6.0 installation. MongoDB 6.0 is end of life, so the commands below use 8.0 syntax. Rehearse on a test environment first.

## 🧩 Placeholders

| Placeholder | Meaning |
|---|---|
| `<NODE1_FQDN>`, `<NODE2_FQDN>`, `<NODE3_FQDN>` | resolvable host names of the members |
| `<DATA_DISK>` | empty block device for data, for example the disk shown by `lsblk` |
| `<REPLSET_NAME>` | replica set name |
| `<ADMIN_USER>` | first administrative user |

## 📦 Repository and packages (all nodes)

Create `/etc/yum.repos.d/mongodb-org-8.0.repo`:

```ini
[mongodb-org-8.0]
name=MongoDB Repository
baseurl=https://repo.mongodb.org/yum/redhat/$releasever/mongodb-org/8.0/x86_64/
gpgcheck=1
enabled=1
gpgkey=https://pgp.mongodb.com/server-8.0.asc
```

Keep TLS verification and GPG checks enabled.

```bash
sudo dnf install -y mongodb-org
```

## 🗄️ Dedicated data volume (all nodes)

> ⚠️ `pvcreate` and `mkfs` destroy anything on the device. Confirm with `lsblk -f` that `<DATA_DISK>` is empty.

```bash
lsblk -f
sudo pvcreate <DATA_DISK>
sudo vgcreate mongoVG <DATA_DISK>
sudo lvcreate -l 100%FREE -n mongoLV mongoVG
sudo mkfs.xfs /dev/mongoVG/mongoLV

sudo mkdir -p /mongo
echo "/dev/mongoVG/mongoLV  /mongo  xfs  defaults,noatime  0 0" | sudo tee -a /etc/fstab
sudo mount -a

sudo mkdir -p /mongo/data /mongo/log
sudo chown -R mongod:mongod /mongo
```

XFS is the file system MongoDB recommends for WiredTiger.

## 🔐 SELinux and firewall (all nodes)

Leave both enabled and open only what is needed.

```bash
# Label the custom directories (semanage comes from policycoreutils-python-utils)
sudo semanage fcontext -a -t mongod_var_lib_t '/mongo/data(/.*)?'
sudo semanage fcontext -a -t mongod_log_t '/mongo/log(/.*)?'
sudo restorecon -Rv /mongo

# Allow the MongoDB port from the database subnet only
sudo firewall-cmd --permanent --add-rich-rule='rule family="ipv4" source address="<DB_SUBNET_CIDR>" port port="27017" protocol="tcp" accept'
sudo firewall-cmd --reload
```

💡 If `mongod` still gets SELinux denials, install the MongoDB SELinux policy described in the official installation page for your version.

## 🔑 Key file for member authentication

Generate it once, copy the same file to every member over a secure channel.

```bash
openssl rand -base64 756 > mongo-keyfile
sudo install -o mongod -g mongod -m 400 mongo-keyfile /mongo/keyfile
sudo restorecon -v /mongo/keyfile
shred -u mongo-keyfile
```

## 🧾 Configuration file (all data nodes)

`/etc/mongod.conf`:

```yaml
systemLog:
  destination: file
  logAppend: true
  path: /mongo/log/mongod.log

storage:
  dbPath: /mongo/data

processManagement:
  timeZoneInfo: /usr/share/zoneinfo

net:
  port: 27017
  # Listen on localhost and this node's own name, not on every interface.
  bindIp: localhost,<THIS_NODE_FQDN>

security:
  keyFile: /mongo/keyfile     # also turns on client authorization

replication:
  replSetName: <REPLSET_NAME>
```

Journaling is always on in current versions; the old `storage.journal.enabled` option was removed in 6.1 and stops `mongod` from starting.

```bash
sudo systemctl enable --now mongod
sudo systemctl status mongod
```

## 🚀 Initiate the replica set (first node only)

Connect locally with `mongosh`. Until the first user exists, the localhost exception allows these steps.

```javascript
rs.initiate({
  _id: "<REPLSET_NAME>",
  members: [{ _id: 0, host: "<NODE1_FQDN>:27017" }]
})

// Wait until the prompt shows PRIMARY, then create the first administrator.
db.getSiblingDB("admin").createUser({
  "user": "<ADMIN_USER>",
  "pwd": passwordPrompt(),
  "roles": [ { role: "root", db: "admin" } ]
})
```

Log in again with authentication and add the other members:

```bash
mongosh "mongodb://<NODE1_FQDN>:27017/?replicaSet=<REPLSET_NAME>" -u <ADMIN_USER> -p --authenticationDatabase admin
```

```javascript
rs.add("<NODE2_FQDN>:27017")
rs.add("<NODE3_FQDN>:27017")
rs.status()
```

## ⚖️ Arbiter instead of a third data node

Prefer three data-bearing members. An arbiter votes but holds no data, so losing one data node leaves `majority` writes unable to complete.

The arbiter uses the same configuration file with its own small `dbPath`:

```bash
sudo mkdir -p /var/lib/mongo/arb
sudo chown mongod:mongod /var/lib/mongo/arb
# in /etc/mongod.conf:  storage.dbPath: /var/lib/mongo/arb
```

Since 5.0, `rs.addArb()` is refused until a cluster-wide default write concern is set:

```javascript
// On the primary. w:1 means a write is acknowledged by the primary alone and
// can be rolled back after a failover. Decide this with the application owner.
db.adminCommand({ setDefaultRWConcern: 1, defaultWriteConcern: { w: 1 } })
rs.addArb("<ARBITER_FQDN>:27017")
```

Remove a member by the exact `host:port` shown in `rs.conf()`:

```javascript
rs.remove("<MEMBER_FQDN>:27017")
```

## 🚨 Error: cannot write PID file

This appears when the configuration sets `fork` or `pidFilePath` and `/var/run/mongodb` is gone after a reboot. Do not edit the unit file under `/usr/lib/systemd`, a package update overwrites it. Use a drop-in:

```bash
sudo systemctl edit mongod
```

```ini
[Service]
RuntimeDirectory=mongodb
RuntimeDirectoryMode=0755
```

```bash
sudo systemctl restart mongod
```

## 🧹 Uninstall

> ⚠️ This permanently removes the database. Take and verify a backup first, and check the host name twice. The delete commands are commented out on purpose.

```bash
sudo systemctl disable --now mongod
sudo dnf remove 'mongodb-org*' 'mongodb-mongosh*' 'mongodb-database-tools*'
# sudo rm -rf /mongo/data /mongo/log
# sudo rm -rf /var/lib/mongo /var/log/mongodb
```

⬅️ [Back to MongoDB](../../README.md)
