#!/usr/bin/env bash
#
# mysqldump_backup_restore.sh
#
# Purpose : Logical backup of one MySQL / MariaDB database with mysqldump (consistent, includes routines, triggers and events) and a guarded restore.
# Tested  : MySQL 8.0, MariaDB 10.6 (client tools)
# Changes : "backup" writes one .sql file. "restore" overwrites objects in the target database and asks for confirmation.
# Usage   : ./mysqldump_backup_restore.sh backup  <DB_NAME> [TABLE ...]
#           ./mysqldump_backup_restore.sh restore <DB_NAME> <DUMP_FILE>
#           Credentials: put them in a protected option file (chmod 600) and point to it with
#           MYSQL_DEFAULTS_FILE, e.g. a [client] section with user= and password=. Nothing is
#           ever passed on the command line.
#
# Author  : Mohamed Abouhashem

set -euo pipefail

BACKUP_DIR="${BACKUP_DIR:-<BACKUP_DIR>}"
DEFAULTS_FILE="${MYSQL_DEFAULTS_FILE:-$HOME/.my.cnf}"

[[ -f "$DEFAULTS_FILE" ]] || { echo "Option file not found: $DEFAULTS_FILE" >&2; exit 1; }

action="${1:-}"
db="${2:-}"
[[ -n "$action" && -n "$db" ]] || { sed -n '9,13p' "$0" | sed 's/^# \{0,1\}//'; exit 1; }

case "$action" in
  backup)
    shift 2
    mkdir -p "$BACKUP_DIR"
    stamp="$(date +%Y%m%d_%H%M%S)"
    suffix=""
    [[ $# -gt 0 ]] && suffix="_tables"
    out="$BACKUP_DIR/${db}${suffix}_${stamp}.sql"

    # --single-transaction : consistent snapshot of InnoDB tables without locking them
    # --routines/--triggers/--events : mysqldump skips routines and events by default
    # --column-statistics=0 : needed only when a MySQL 8 client dumps from a MySQL 5.7 / MariaDB
    #                         server; remove the option if your client does not know it.
    mysqldump --defaults-extra-file="$DEFAULTS_FILE" \
              --single-transaction --routines --triggers --events \
              --column-statistics=0 \
              "$db" "$@" > "$out"

    echo "Backup written: $out ($(du -h "$out" | cut -f1))"
    ;;

  restore)
    dump="${3:-}"
    [[ -f "$dump" ]] || { echo "Dump file not found: $dump" >&2; exit 1; }

    echo "WARNING: this loads $dump into database '$db'."
    echo "Existing tables with the same names in '$db' will be replaced."
    read -r -p "Type the database name to continue: " answer
    [[ "$answer" == "$db" ]] || { echo "Cancelled."; exit 1; }

    # Create the database only if it is missing. Dropping it first is left to you:
    #   mysql -e "DROP DATABASE <DB_NAME>"   (run it by hand, after checking the target)
    mysql --defaults-extra-file="$DEFAULTS_FILE" -e "CREATE DATABASE IF NOT EXISTS \`$db\`"
    mysql --defaults-extra-file="$DEFAULTS_FILE" "$db" < "$dump"
    echo "Restore finished."
    ;;

  *)
    echo "Unknown action: $action" >&2
    exit 1
    ;;
esac
