# 🐧 Linux for DBAs

Scripts grouped by task. Every script starts with a header that says what it does, which versions it was tested on, and whether it changes anything.

> 🤖 This page is generated from the script headers. 🆕 New scripts are added regularly.

## 📑 Contents

- [🗄️ Storage and space](#storage) (1)
- [🔐 Security](#security) (1)

## 🗄️ Storage and space
<a id="storage"></a>

| Script | What it does |
|---|---|
| [lvm_db_mount_points.sh](storage/lvm_db_mount_points.sh) | Creates or extends LVM-backed XFS mount points for database software, data and backups. |

## 🔐 Security
<a id="security"></a>

| Script | What it does |
|---|---|
| [create_log_reader_account.sh](security/create_log_reader_account.sh) | Create a key-only Linux account that can read one database log directory, for a central log collector. |

⬅️ [Back to all technologies](../README.md)
