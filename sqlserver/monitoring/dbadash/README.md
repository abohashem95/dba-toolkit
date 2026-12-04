# 📡 Case study: central SQL Server monitoring and alerting with DBADash

How I set up monitoring and email alerting for about 30 SQL Server instances on mixed versions, so the team learns about problems the same day instead of finding them later.

![SQL Server](https://img.shields.io/badge/SQL%20Server-2014%20--%202022-CC2927?style=flat-square&logo=microsoftsqlserver&logoColor=white) ![Instances](https://img.shields.io/badge/instances-~30-blue?style=flat-square) ![DBADash](https://img.shields.io/badge/monitoring-DBADash-2F81F7?style=flat-square) ![Alerts](https://img.shields.io/badge/alerts-email-orange?style=flat-square)

## 😟 The problem

- 🖥️ Around **30 SQL Server instances**, on different versions (2014, 2016, 2019, 2022).
- 🔍 No single place to see their health. Each server was checked by hand, when someone remembered.
- 💥 Problems such as a **failed backup** or a **failed job** were often discovered days later, usually when someone needed that backup or that data.
- 🐢 Performance complaints ("the system is slow") arrived before the DBA team knew anything was wrong.

## 💡 The solution

[DBADash](https://dbadash.com/) is a free, open-source monitoring tool for SQL Server. It collects data from every instance into one repository database and shows it in a desktop GUI.

```
 SQL Server instances (x30)       DBADash service          Repository DB         DBA team
 2014 / 2016 / 2019 / 2022  ───►  collects metrics,  ───►  history, config,  ───►  GUI dashboards
 monitoring login                 job / backup status      alert rules             + email alerts
```

### 🛠️ What I did

1. ⚙️ **Installed the DBADash service** and created the central **repository database**.
2. 🔗 **Added all ~30 instances** with a dedicated, least-privilege monitoring login (no sysadmin), following the DBADash documentation.
3. 🎚️ **Set thresholds and alert rules** for the problems that hurt us most (table below).
4. 📧 **Configured email notifications** so alerts reach the DBA team mailbox.
5. 🧾 **Added SQL Server Agent jobs with my own T-SQL checks** for cases I wanted to control in more detail. Their results are delivered by email together with the DBADash alerts.
6. 🔕 **Tuned the thresholds** after the first weeks to cut noise, so every email is worth reading.

## 🚨 What is monitored and alerted

| | Area | Alert when |
|---|---|---|
| 💾 | Backups | full / log backup is older than the agreed interval (late or missing backup) |
| ❌ | SQL Agent jobs | a job fails |
| ⏳ | Long-running queries | a query runs longer than the threshold |
| 🔒 | Blocking | sessions are blocked longer than the threshold |
| 🗄️ | Disk space | a drive drops below the free-space threshold |
| 🛡️ | Always On AG | a replica or database is not healthy / not synchronizing |
| 🔥 | CPU | sustained high CPU usage |

## 🏆 Result

- ✅ A failed or late backup is now known **the same day**, not discovered later when it is needed.
- ✅ Failed jobs, blocking and long-running queries are seen and handled **before users report them**.
- ✅ One dashboard shows the health of all instances, so daily checks take minutes instead of logging in to each server.
- ✅ The same setup covers every version in the estate (2014, 2016, 2019, 2022).

## 🧭 If you want to build the same

1. 📖 Read the [DBADash documentation](https://dbadash.com/) and install the service on a utility server (not on a production SQL Server).
2. 🗃️ Create the repository database on an instance with enough space for history; set data retention to what you really need.
3. 🔐 Create the monitoring login on every instance with only the permissions DBADash documents.
4. 🧪 Add instances in batches, check that collection works, then move on.
5. 🎯 Start with a few high-value alerts (backups, failed jobs, disk space, AG), then add more.
6. 📉 Review alert noise weekly for the first month and adjust thresholds.

## 🧠 Skills shown

`SQL Server 2014 - 2022` · `Monitoring design` · `DBADash` · `Alerting` · `SQL Server Agent` · `T-SQL` · `Always On AG` · `Backup monitoring` · `Performance troubleshooting`

---
📷 *Screenshots are not included: they show internal server and database names.*

⬅️ [Back to SQL Server](../../README.md)
