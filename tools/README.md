# 🧰 Data platform tools (Superset, Trino, Docker)

Scripts grouped by task. Every script starts with a header that says what it does, which versions it was tested on, and whether it changes anything.

> 🤖 This page is generated from the script headers. 🆕 New scripts are added regularly.

## 📑 Contents

- [📡 Monitoring](#monitoring) (1)
- [🧱 Installation](#installation) (5)
- [🧹 Maintenance](#maintenance) (2)
- [🚑 Troubleshooting](#troubleshooting) (1)

## 📡 Monitoring
<a id="monitoring"></a>

| Script | What it does |
|---|---|
| [superset/superset_query_usage.sql](monitoring/superset/superset_query_usage.sql) | Report SQL Lab usage and audit data-changing statements from the Apache Superset metadata database. |

## 🧱 Installation
<a id="installation"></a>

| Script | What it does |
|---|---|
| [docker/install_docker.sh](installation/docker/install_docker.sh) | Install Docker Engine on a RHEL-family server, optionally on a custom data directory, and start it at boot. |
| [docker/n8n_container.sh](installation/docker/n8n_container.sh) | Run n8n in Docker with a persistent volume and automatic restart. |
| [superset (guide)](installation/superset/README.md) | Step-by-step production-style install of Apache Superset with a PostgreSQL metadata database, Redis cache, Celery workers and systemd services. |
| [superset/superset_config.py](installation/superset/superset_config.py) | Sample Apache Superset 5 configuration with a PostgreSQL metadata DB, Redis cache and Celery for SQL Lab. |
| [trino (guide)](installation/trino/README.md) | Run a single-node Trino container, connect it to a MongoDB replica set and expose it to Apache Superset. |

## 🧹 Maintenance
<a id="maintenance"></a>

| Script | What it does |
|---|---|
| [docker/upgrade_container_image.sh](maintenance/docker/upgrade_container_image.sh) | Upgrade a container to a new image tag after backing up its data volume, keeping the old container for rollback. |
| [superset/superset_delete_user_data.sql](maintenance/superset/superset_delete_user_data.sql) | Remove a Superset user's data and hand shared objects over to another user so the user can be deleted. |

## 🚑 Troubleshooting
<a id="troubleshooting"></a>

| Script | What it does |
|---|---|
| [trino/mongodb_schema_fix.js](troubleshooting/trino/mongodb_schema_fix.js) | Fix the Trino MongoDB connector's _schema collection so _id is visible and ObjectId columns are exposed as varchar. |

⬅️ [Back to all technologies](../README.md)
