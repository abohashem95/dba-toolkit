#!/usr/bin/env bash
#
# xtrabackup_full.sh
#
# Purpose : Start a new backup set with a full physical backup, point the
#           "current" symlink at it, and remove backup sets older than
#           KEEP_SETS.
# Tested  : Percona XtraBackup 8.0 with MySQL 8.0
#           (MariaDB: set XTRABACKUP=mariabackup)
# Changes : Writes to BASE_DIR and deletes old backup sets there.
# Usage   : ./xtrabackup_full.sh
#           BASE_DIR=/backup/xtrabackup KEEP_SETS=2 ./xtrabackup_full.sh
#
# Author  : Mohamed Abouhashem

set -euo pipefail

BASE_DIR="${BASE_DIR:-/backup/xtrabackup}"
CNF="${CNF:-/etc/mysql/xtrabackup.cnf}"      # holds [xtrabackup] user/password
KEEP_SETS="${KEEP_SETS:-2}"                    # full sets to keep, incl. the new one
XTRABACKUP="${XTRABACKUP:-xtrabackup}"

STAMP="$(date +%Y%m%d_%H%M)"
SET_DIR="$BASE_DIR/set_$STAMP"
LOG_DIR="$BASE_DIR/logs"
LOG_FILE="$LOG_DIR/full_$STAMP.log"

mkdir -p "$LOG_DIR"
log() { echo "$(date '+%F %T') $*" | tee -a "$LOG_FILE"; }

[[ -r "$CNF" ]] || { log "ERROR: cannot read $CNF"; exit 1; }

mkdir -p "$SET_DIR"
log "Full backup to $SET_DIR/full"

# --defaults-extra-file must be the first option.
if "$XTRABACKUP" --defaults-extra-file="$CNF" --backup \
       --target-dir="$SET_DIR/full" >>"$LOG_FILE" 2>&1; then
    log "Full backup completed"
else
    log "ERROR: full backup failed, see $LOG_FILE"
    rm -rf "$SET_DIR"
    exit 1
fi

# Only switch "current" after a successful backup.
ln -sfn "$SET_DIR" "$BASE_DIR/current"
log "current -> $SET_DIR"

# Retention: keep the newest KEEP_SETS sets.
mapfile -t OLD_SETS < <(ls -1dt "$BASE_DIR"/set_* 2>/dev/null | tail -n +"$((KEEP_SETS + 1))")
for old in "${OLD_SETS[@]}"; do
    log "Removing old set $old"
    rm -rf "$old"
done

log "Done. Size: $(du -sh "$SET_DIR" | cut -f1)"
