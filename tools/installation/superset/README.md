# 📊 Apache Superset 5 on RHEL 8 with PostgreSQL, Redis and Celery

Step-by-step production-style install of Apache Superset with a PostgreSQL metadata database, Redis cache, Celery workers and systemd services.

![Superset](https://img.shields.io/badge/Superset-5.x-20A6C9?style=flat-square&logo=apache&logoColor=white)
![PostgreSQL](https://img.shields.io/badge/PostgreSQL-17-4169E1?style=flat-square&logo=postgresql&logoColor=white)
![Redis](https://img.shields.io/badge/Redis-cache-DC382D?style=flat-square&logo=redis&logoColor=white)

## 🧩 Components

| | Component | Role |
|---|---|---|
| 🌐 | Nginx | Reverse proxy in front of gunicorn |
| 🐍 | Superset in a Python 3.12 venv | Web app (gunicorn + gevent) |
| 🗄️ | PostgreSQL 17 | Metadata database (never use SQLite in production) |
| ⚡ | Redis | Cache, Celery broker and results backend |
| 🧵 | Celery | Long-running SQL Lab queries |

> ⚠️ All names below (`<SUPERSET_HOME>`, `<SUPERSET_DB>`, ...) are placeholders. Passwords are never written in files: generate them and keep them in a secret store.

## 🗂️ 1. Packages and PostgreSQL

```bash
dnf install -y python3.12 python3.12-devel gcc make wget openssl-devel bzip2-devel \
    libffi-devel zlib-devel sqlite-devel openldap-devel unixODBC-devel nginx redis
systemctl enable --now redis

# PostgreSQL 17 from the PGDG repository
dnf install -y https://download.postgresql.org/pub/repos/yum/reporpms/EL-8-x86_64/pgdg-redhat-repo-latest.noarch.rpm
dnf -qy module disable postgresql
dnf install -y postgresql17-server postgresql17-devel
/usr/pgsql-17/bin/postgresql-17-setup initdb
systemctl enable --now postgresql-17
```

Create the metadata database (password prompted, not typed on the command line history):

```sql
CREATE DATABASE <SUPERSET_DB>;
CREATE USER <SUPERSET_DB_USER>;
\password <SUPERSET_DB_USER>
ALTER DATABASE <SUPERSET_DB> OWNER TO <SUPERSET_DB_USER>;
```

## 🐍 2. Virtual environment

```bash
useradd superset
mkdir -p <SUPERSET_HOME>/log && chown -R superset:superset <SUPERSET_HOME>
su - superset
cd <SUPERSET_HOME>
python3.12 -m venv venv
. venv/bin/activate
pip install --upgrade pip
pip install apache-superset psycopg2-binary Pillow gevent gunicorn flower openpyxl
```

Install only the database drivers you need (each one is a separate `pip install`):

| 🔌 Source | Driver |
|---|---|
| SQL Server | `pymssql` or `pyodbc` (+ Microsoft ODBC driver) |
| Oracle | `oracledb` |
| MySQL / MariaDB | `mysqlclient` or `pymysql` |
| ClickHouse | `clickhouse-connect` |
| Apache Drill | `sqlalchemy-drill` |

## 🔐 3. Configuration

Copy [superset_config.py](superset_config.py) to `<SUPERSET_HOME>/superset_config.py`. It reads the secret key and the metadata database URI from environment variables.

```bash
export SUPERSET_SECRET_KEY="$(openssl rand -base64 42)"      # store it, do not lose it
export SUPERSET_DB_URI="postgresql://<SUPERSET_DB_USER>:<PASSWORD>@localhost/<SUPERSET_DB>"
export SUPERSET_CONFIG_PATH=<SUPERSET_HOME>/superset_config.py
export FLASK_APP=superset

superset db upgrade
superset fab create-admin
superset init
```

> 💡 Put the three exports in a root-only environment file (`chmod 600`) and load it from the systemd units with `EnvironmentFile=` so the secrets are not in the unit files.

## ⏰ 4. systemd services

`/etc/systemd/system/superset.service`:

```ini
[Unit]
Description=Apache Superset
After=network.target postgresql-17.service redis.service

[Service]
User=superset
Group=superset
EnvironmentFile=<SECRETS_ENV_FILE>
Environment=SUPERSET_CONFIG_PATH=<SUPERSET_HOME>/superset_config.py
ExecStart=<SUPERSET_HOME>/venv/bin/gunicorn -w 4 -k gevent --timeout 900 -b 127.0.0.1:8088 --limit-request-line 0 --limit-request-field_size 0 "superset.app:create_app()"
Restart=on-failure
RestartSec=5s

[Install]
WantedBy=multi-user.target
```

`/etc/systemd/system/celery.service` (same `[Unit]`, `User`, `EnvironmentFile`):

```ini
[Service]
User=superset
Group=superset
EnvironmentFile=<SECRETS_ENV_FILE>
Environment=SUPERSET_CONFIG_PATH=<SUPERSET_HOME>/superset_config.py
ExecStart=<SUPERSET_HOME>/venv/bin/celery --app=superset.tasks.celery_app:app worker --pool=prefork -O fair -c 4
Restart=on-failure
RestartSec=5s
```

```bash
systemctl daemon-reload
systemctl enable --now superset celery
```

> ⚠️ Flower has no authentication by default. If you run it, bind it to localhost or protect it with `--basic-auth`; do not expose it as is.

## 🌐 5. Nginx reverse proxy

`/etc/nginx/conf.d/superset.conf`:

```nginx
server {
    listen 80;
    server_name <SUPERSET_HOSTNAME>;

    location / {
        proxy_pass http://127.0.0.1:8088;
        proxy_set_header Host $http_host;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_read_timeout 900;
    }
}
```

```bash
nginx -t && systemctl enable --now nginx
firewall-cmd --permanent --add-service=http --add-service=https && firewall-cmd --reload
```

Use HTTPS in production (certificate on Nginx).

## 🚨 Known errors

| ⚠️ Error | Fix |
|---|---|
| `Refusing to start due to insecure SECRET_KEY` | Set a strong `SECRET_KEY` (`openssl rand -base64 42`) |
| `Could not locate a Flask application` | `export FLASK_APP=superset` |
| `urllib3 v2 only supports OpenSSL 1.1.1+` | Use a Python build linked to OpenSSL 1.1.1+ (RHEL 8 is fine) or pin an older `urllib3` |
| `No module named '_bz2'` | Install `bzip2-devel` before building or installing Python |
| Garbled Arabic / non-ASCII characters in CSV export | `CSV_EXPORT = {"encoding": "utf-8-sig"}` (already in the sample config) |

## 💾 Backup

Back up the metadata database daily, for example with [pg_dump_daily.sh](../../../postgresql/backup-recovery/pg_dump_daily.sh), and keep a copy of `superset_config.py` and the secret key.

⬅️ [Back to Tools](../../../README.md)
