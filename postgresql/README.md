# 🐘 PostgreSQL

Scripts grouped by task. Every script starts with a header that says what it does, which versions it was tested on, and whether it changes anything.

> 🤖 This page is generated from the script headers. 🆕 New scripts are added regularly.

## 📑 Contents

- [📡 Monitoring](#monitoring) (1)
- [🛡️ High availability](#high-availability) (1)

## 📡 Monitoring
<a id="monitoring"></a>

| Script | What it does |
|---|---|
| [blocking_sessions.sql](monitoring/blocking_sessions.sql) | Find who is blocking whom, what they are running, and for how long. |

## 🛡️ High availability
<a id="high-availability"></a>

| Script | What it does |
|---|---|
| [patroni/patroni_etcd_checks.sh](high-availability/patroni/patroni_etcd_checks.sh) | Quick health check of a Patroni cluster and its etcd DCS: cluster members and roles, replication lag, etcd endpoint health, DB size, and active alarms. |

⬅️ [Back to all technologies](../README.md)
