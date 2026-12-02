#!/usr/bin/env bash
#
# xtrabackup_incremental.sh
#
# Purpose : Take an incremental backup on top of the latest backup in the
#           current set (the full backup, or the last incremental).
# Tested  : Percona XtraBackup 8.0 with MySQL 8.0
#           (MariaDB: set XTRABACKUP=mariabackup)
# Changes : Writes a new inc_* directory under BASE_DIR/current.
# Usage   : ./xtrabackup_incremental.sh      (run hourly from cron)
#
# Author  : Mohamed Abouhashem

set -euo pipefail

BASE_DIR="${BASE_DIR:-/backup/xtrabackup}"
CNF="${CNF:-/etc/mysql/xtrabackup.cnf}"
XTRABACKUP="${XTRABACKUP:-xtrabackup}"

CURRENT="$BASE_DIR/current"
STAMP="$(date +%Y%m%d%H%M)"
LOG_DIR="$BASE_DIR/logs"
LOG_FILE="$LOG_DIR/incremental_$STAMP.log"

mkdir -p "$LOG_DIR"
log() { echo "$(date '+%F %T') $*" | tee -a "$LOG_FILE"; }

if [[ ! -d "$CURRENT/full" ]]; then
    log "ERROR: no full backup in $CURRENT. Run xtrabackup_full.sh first."
    exit 1
fi

# Base = newest incremental, or the full backup if there is none yet.
LAST_INC="$(ls -1d "$CURRENT"/inc_* 2>/dev/null | sort | tail -n 1 || true)"
BASEDIR="${LAST_INC:-$CURRENT/full}"
TARGET="$CURRENT/inc_$STAMP"

if [[ -e "$TARGET" ]]; then
    log "ERROR: $TARGET already exists (two runs in the same minute?)"
    exit 1
fi

log "Incremental to $TARGET (base: $BASEDIR)"
if "$XTRABACKUP" --defaults-extra-file="$CNF" --backup \
       --target-dir="$TARGET" \
       --incremental-basedir="$BASEDIR" >>"$LOG_FILE" 2>&1; then
    log "Incremental completed. Size: $(du -sh "$TARGET" | cut -f1)"
else
    # Remove the broken directory so the next run does not use it as base.
    log "ERROR: incremental failed, see $LOG_FILE"
    rm -rf "$TARGET"
    exit 1
fi
