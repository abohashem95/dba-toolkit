# dba-toolkit

Practical scripts I use as a Database Administrator across **Oracle, SQL Server, PostgreSQL, MySQL and MongoDB**.

Every script here comes from real production work. Each one has been cleaned (no hostnames, IPs, users or company data), reviewed, and documented so you can run it safely on your own systems.

## Layout

```
oracle/        health checks, space, RMAN, Data Guard, RAC, tuning
sqlserver/     Always On, tempdb, monitoring jobs, security
postgresql/    locks, Patroni / etcd, tuning, backup
mysql/         XtraBackup, Galera, ProxySQL, users
mongodb/       administration and backup
```

New scripts are added regularly.

## How to use

1. Read the header of the script first. It tells you what it does, which versions it was tested on, and whether it changes anything.
2. Replace placeholders such as `<DB_NAME>` or `<BACKUP_DIR>` with your own values.
3. Run read-only checks anywhere. Run anything that kills sessions, drops objects or restores data **only after testing it on a non-production system**.

## Tools I build on

Some monitoring here works alongside well-known community tools. They are not included in this repo; get them from their authors:

- [Ola Hallengren's SQL Server Maintenance Solution](https://ola.hallengren.com/)
- [sp_WhoIsActive](https://github.com/amachanic/sp_whoisactive) by Adam Machanic
- [Percona XtraBackup](https://www.percona.com/software/mysql-database/percona-xtrabackup)

## Author

**Mohamed Abouhashem** – Database Administrator
[LinkedIn](https://linkedin.com/in/abohashem95)

## License

MIT – see [LICENSE](LICENSE).
