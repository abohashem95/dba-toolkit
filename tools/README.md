# 🧰 Data platform tools (Superset, Trino, Docker)

Scripts grouped by task. Every script starts with a header that says what it does, which versions it was tested on, and whether it changes anything.

> 🤖 This page is generated from the script headers. 🆕 New scripts are added regularly.

## 📑 Contents

- [📡 Monitoring](#monitoring) (1)
- [🧹 Maintenance](#maintenance) (1)

## 📡 Monitoring
<a id="monitoring"></a>

| Script | What it does |
|---|---|
| [superset/superset_query_usage.sql](monitoring/superset/superset_query_usage.sql) | Report SQL Lab usage and audit data-changing statements from the Apache Superset metadata database. |

## 🧹 Maintenance
<a id="maintenance"></a>

| Script | What it does |
|---|---|
| [superset/superset_delete_user_data.sql](maintenance/superset/superset_delete_user_data.sql) | Remove a Superset user's data and hand shared objects over to another user so the user can be deleted. |

⬅️ [Back to all technologies](../README.md)
