# 🐬 Install MySQL 8.0 or Percona Server on RHEL-compatible Linux

Package install of MySQL Community or Percona Server 8.0, with the data directory on its own LVM volume and first-run hardening.

![MySQL](https://img.shields.io/badge/MySQL-8.0-4479A1?style=flat-square&logo=mysql&logoColor=white) ![Percona](https://img.shields.io/badge/Percona%20Server-8.0-EB5C26?style=flat-square) ![RHEL](https://img.shields.io/badge/RHEL-8%20%7C%209-EE0000?style=flat-square&logo=redhat&logoColor=white)

## 🧭 Plan

| Item | Value used below |
|---|---|
| Data volume | `/dev/<DISK>` as LVM volume group `<VG_NAME>`, logical volume `data` |
| Mount point | `/mysql` (data in `/mysql/data`, logs in `/mysql/log`) |
| File system | XFS |
| Port | 3306/tcp |

## 💾 Prepare the data volume

> ⚠️ `fdisk`, `pvcreate` and `mkfs` destroy data on the disk. Confirm the device name with `lsblk` first, and use only a disk that is empty.

```bash
lsblk
# fdisk /dev/<DISK>                       # create one partition, type Linux LVM
# pvcreate /dev/<DISK>1
# vgcreate <VG_NAME> /dev/<DISK>1
# lvcreate -n data -l 100%FREE <VG_NAME>
# mkfs.xfs /dev/mapper/<VG_NAME>-data
```

Mount it at boot:

```bash
mkdir /mysql
echo '/dev/mapper/<VG_NAME>-data  /mysql  xfs  defaults  0 0' >> /etc/fstab
mount -a
mkdir /mysql/data /mysql/log
chown -R mysql:mysql /mysql
df -h /mysql
```

The `mysql` user exists only after the packages are installed. If you prepare the volume first, run the `chown` after step 1 below.

## 📦 Option A: MySQL Community from the vendor repository

Use the official MySQL repository package for your OS release, then install the server. Pin the version you tested.

```bash
dnf install mysql-community-server
systemctl enable --now mysqld
```

## 📦 Option B: Percona Server

```bash
dnf install https://repo.percona.com/yum/percona-release-latest.noarch.rpm
percona-release setup ps80
dnf install percona-server-server
systemctl enable --now mysqld
```

## 🔧 Move the data directory

Do this before the instance holds real data.

```bash
systemctl stop mysqld
mv /var/lib/mysql/* /mysql/data/
```

Edit `/etc/my.cnf`:

```ini
[mysqld]
datadir  = /mysql/data
socket   = /var/lib/mysql/mysql.sock
log-error = /mysql/log/mysqld.log
```

On systems with SELinux enforcing, label the new paths or the service will not start:

```bash
semanage fcontext -a -t mysqld_db_t "/mysql/data(/.*)?"
semanage fcontext -a -t mysqld_log_t "/mysql/log(/.*)?"
restorecon -Rv /mysql
```

```bash
systemctl start mysqld
systemctl status mysqld
```

If the data directory has to be case-insensitive (`lower_case_table_names=1`), that must be chosen at initialisation: see [lower_case_table_names.md](lower_case_table_names.md).

## 🔐 First login and hardening

```bash
grep 'temporary password' /mysql/log/mysqld.log
mysql_secure_installation
```

The temporary root password is expired: the first command you can run is the password change. Answer yes to removing anonymous users, disallowing remote root login and removing the test database, and enable the `validate_password` component at the MEDIUM level or higher.

## ✅ Verify

```sql
SELECT @@version, @@datadir, @@log_error;
SELECT user, host FROM mysql.user;
```

Open the port only to the application and DBA networks:

```bash
firewall-cmd --permanent --add-rich-rule='rule family="ipv4" source address="<APP_NETWORK>" port port="3306" protocol="tcp" accept'
firewall-cmd --reload
```

## 💡 Tips

- Keep `skip_name_resolve=ON` and create accounts by IP or subnet, not by host name.
- Review the first tuning pass with `health-check/config_review.sql` after a normal week of load.

---
⬅️ [Back to MySQL](../README.md)
