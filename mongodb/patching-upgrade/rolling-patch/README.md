# ⬆️ MongoDB rolling patch of a replica set

Apply a minor release to a replica set on RHEL one member at a time, with the primary patched last.

![MongoDB](https://img.shields.io/badge/MongoDB-4.4%20%7C%205.0%20%7C%206.0-47A248?style=flat-square&logo=mongodb&logoColor=white)
![RHEL](https://img.shields.io/badge/RHEL-8-EE0000?style=flat-square&logo=redhat&logoColor=white)

> ⚠️ This covers patch releases inside one major version (for example 6.0.x to a later 6.0.x). Major upgrades have extra steps, including feature compatibility version, and must follow the release notes. The listed versions are end of life; the same method applies to supported releases.

## 🧭 Order of work

| Step | Member | Why |
|---|---|---|
| 1 | Arbiter, if any | holds no data, lowest risk |
| 2 | Secondaries, one at a time | the primary keeps serving writes |
| 3 | Old primary, after `rs.stepDown()` | one short, planned election |

In a primary-secondary-arbiter set, `majority` writes cannot complete while either data node is down. Plan the window accordingly.

## ✅ Pre-checks

Run the health check on the primary. Every member must be healthy and replication lag close to zero.

```bash
mongosh "<MONGO_URI>" -u <ADMIN_USER> -p --authenticationDatabase admin --file replica_set_health.js
```

Script: [replica_set_health.js](../../health-check/replica_set_health.js)

On every node, record the current state and keep a copy of the configuration:

```bash
cat /etc/redhat-release
df -h
rpm -qa 'mongodb*' | sort
systemctl status mongod
sudo cp -p /etc/mongod.conf /etc/mongod.conf.bak_$(date +%F)
```

💡 Take a verified backup before you start (`mongodump --oplog` or a storage snapshot). Copying `dbPath` is only a valid backup while `mongod` is stopped on that node.

## 📦 Get the packages

With repository access:

```bash
dnf --showduplicates list mongodb-org
```

Without internet access, download the RPMs on a connected host with the same OS release, then copy them over:

```bash
dnf download --resolve --destdir <RPM_DIR> \
  mongodb-org-<TARGET_VERSION> mongodb-org-database-<TARGET_VERSION> \
  mongodb-org-server-<TARGET_VERSION> mongodb-org-mongos-<TARGET_VERSION> \
  mongodb-org-tools-<TARGET_VERSION> mongodb-org-database-tools-extra-<TARGET_VERSION> \
  mongodb-database-tools mongodb-mongosh
```

On releases before 5.0 the package list differs (for example `mongodb-org-shell`). Check what is installed with `rpm -qa 'mongodb*'`.

## 🔁 Patch one member

Do this on the arbiter, then on each secondary. Move on only after the member is back.

```bash
sudo systemctl stop mongod

# From the repository: name the exact version so nothing newer slips in
sudo dnf upgrade 'mongodb-org*-<TARGET_VERSION>' mongodb-database-tools mongodb-mongosh

# Or from copied RPMs
# sudo dnf localinstall <RPM_DIR>/*.rpm

sudo systemctl daemon-reload
sudo systemctl start mongod
sudo systemctl status mongod
mongod --version
```

Then run the health check again from the primary and wait for the patched member to return to `SECONDARY` (or `ARBITER`) with no lag.

> ⚠️ Compare `/etc/mongod.conf` with your backup after the upgrade and look for a `mongod.conf.rpmnew` file.

## 👑 Patch the primary

```javascript
// On the current primary. Gives secondaries 30 s to catch up before it steps down.
rs.stepDown(120, 30)
rs.status()
```

Confirm another member is now `PRIMARY`, then patch the old primary with the same steps as above. If you want it to lead again, set a higher `priority` for it in the replica set configuration; otherwise leave the new primary in place.

## 🔙 Rollback

Keep the previous RPMs. Going back to an earlier patch of the same major version is the same rolling method with `dnf downgrade`. Read the release notes first, some releases restrict downgrades.

## 📌 Prevent accidental upgrades

```ini
# /etc/dnf/dnf.conf
exclude=mongodb-org*,mongodb-mongosh,mongodb-database-tools
```

Use `dnf upgrade --disableexcludes=main ...` during the next planned patch.

⬅️ [Back to MongoDB](../../README.md)
