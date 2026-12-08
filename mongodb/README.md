# 🍃 MongoDB

Scripts grouped by task. Every script starts with a header that says what it does, which versions it was tested on, and whether it changes anything.

> 🤖 This page is generated from the script headers. 🆕 New scripts are added regularly.

## 📑 Contents

- [🩺 Health check](#health-check) (1)
- [💾 Backup and recovery](#backup-recovery) (1)
- [🧱 Installation](#installation) (1)
- [⬆️ Patching and upgrade](#patching-upgrade) (1)
- [🧹 Maintenance](#maintenance) (1)

## 🩺 Health check
<a id="health-check"></a>

| Script | What it does |
|---|---|
| [replica_set_health.js](health-check/replica_set_health.js) | Show every replica set member with state, health, uptime and replication lag, and flag problems. |

## 💾 Backup and recovery
<a id="backup-recovery"></a>

| Script | What it does |
|---|---|
| [mongodump_backup.sh](backup-recovery/mongodump_backup.sh) | Take a compressed, point-in-time mongodump archive of a replica set and delete archives older than N days. |

## 🧱 Installation
<a id="installation"></a>

| Script | What it does |
|---|---|
| [replica-set (guide)](installation/replica-set/README.md) | Install MongoDB Community on RHEL-compatible Linux, put the data on its own LVM volume, and build a secured replica set. |

## ⬆️ Patching and upgrade
<a id="patching-upgrade"></a>

| Script | What it does |
|---|---|
| [rolling-patch (guide)](patching-upgrade/rolling-patch/README.md) | Apply a minor release to a replica set on RHEL one member at a time, with the primary patched last. |

## 🧹 Maintenance
<a id="maintenance"></a>

| Script | What it does |
|---|---|
| [clone_database.sh](maintenance/clone_database.sh) | Copy a MongoDB database to a new name on the same deployment, including indexes, without an intermediate file. |

⬅️ [Back to all technologies](../README.md)
