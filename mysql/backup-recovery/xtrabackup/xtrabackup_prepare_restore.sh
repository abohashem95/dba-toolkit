#!/usr/bin/env bash
#
# xtrabackup_prepare_restore.sh
#
# Purpose : Prepare a backup set (full + its incrementals, in order) in a
#           separate work directory, then optionally restore it into an
#           empty MySQL data directory.
#           The original backup set is never modified, so it stays usable.
# Tested  : Percona XtraBackup 8.0 with MySQL 8.0
#           (MariaDB: set XTRABACKUP=mariabackup)
# Changes : Writes to WORK_DIR. With --restore it writes to the target
#           data directory (MySQL must be stopped and the directory empty).
# Usage   : ./xtrabackup_prepare_restore.sh [-s SET_DIR] [-u INC_NAME] [-w WORK_DIR] [--restore TARGET_DATADIR]
#             -s  backup set to use        (default: BASE_DIR/current)
#             -u  stop after this incremental, e.g. inc_202612041400
#                 (point-in-time to that backup; default: apply all)
#             -w  work directory           (default: BASE_DIR/restore_work)
#
# Author  : Mohamed Abouhashem

set -euo pipefail

BASE_DIR="${BASE_DIR:-/backup/xtrabackup}"
XTRABACKUP="${XTRABACKUP:-xtrabackup}"
SET_DIR="$BASE_DIR/current"
UNTIL=""
WORK_DIR="$BASE_DIR/restore_work"
RESTORE_TO=""

while [[ $# -gt 0 ]]; do
    case "$1" in
        -s) SET_DIR="$2"; shift 2 ;;
        -u) UNTIL="$2"; shift 2 ;;
        -w) WORK_DIR="$2"; shift 2 ;;
        --restore) RESTORE_TO="$2"; shift 2 ;;
        *) echo "Unknown option: $1"; exit 2 ;;
    esac
done

SET_DIR="$(readlink -f "$SET_DIR")"
LOG_FILE="$BASE_DIR/logs/prepare_restore_$(date +%Y%m%d%H%M).log"
mkdir -p "$(dirname "$LOG_FILE")"
log() { echo "$(date '+%F %T') $*" | tee -a "$LOG_FILE"; }
run() { "$XTRABACKUP" "$@" >>"$LOG_FILE" 2>&1 || { log "ERROR running: $XTRABACKUP $*"; exit 1; }; }

[[ -d "$SET_DIR/full" ]] || { log "ERROR: $SET_DIR/full not found"; exit 1; }

# Incrementals in order, optionally cut at UNTIL.
mapfile -t INCS < <(ls -1d "$SET_DIR"/inc_* 2>/dev/null | sort)
if [[ -n "$UNTIL" ]]; then
    CUT=()
    for d in "${INCS[@]}"; do
        CUT+=("$d")
        [[ "$(basename "$d")" == "$UNTIL" ]] && break
    done
    [[ "$(basename "${CUT[-1]:-}")" == "$UNTIL" ]] || { log "ERROR: $UNTIL not in $SET_DIR"; exit 1; }
    INCS=("${CUT[@]}")
fi

log "Set: $SET_DIR | incrementals to apply: ${#INCS[@]}"

# Work on a copy so the backup set stays reusable.
if [[ -e "$WORK_DIR" ]]; then
    log "ERROR: $WORK_DIR already exists. Remove it or pass -w."
    exit 1
fi
log "Copying full backup to $WORK_DIR"
cp -a "$SET_DIR/full" "$WORK_DIR"

if [[ ${#INCS[@]} -eq 0 ]]; then
    log "Preparing full backup (no incrementals)"
    run --prepare --target-dir="$WORK_DIR"
else
    # Full and every incremental except the last: --apply-log-only.
    # The last incremental is applied without it, which finishes the prepare.
    log "Preparing full backup (--apply-log-only)"
    run --prepare --apply-log-only --target-dir="$WORK_DIR"
    LAST_INDEX=$(( ${#INCS[@]} - 1 ))
    for i in "${!INCS[@]}"; do
        inc="${INCS[$i]}"
        if [[ $i -lt $LAST_INDEX ]]; then
            log "Applying $(basename "$inc") (--apply-log-only)"
            run --prepare --apply-log-only --target-dir="$WORK_DIR" --incremental-dir="$inc"
        else
            log "Applying $(basename "$inc") (final)"
            run --prepare --target-dir="$WORK_DIR" --incremental-dir="$inc"
        fi
    done
fi
log "Prepared backup is ready in $WORK_DIR"

[[ -z "$RESTORE_TO" ]] && { log "No --restore given. Done."; exit 0; }

# ---- Restore -------------------------------------------------------------
for svc in mysqld mysql mariadb; do
    if systemctl is-active --quiet "$svc" 2>/dev/null; then
        log "ERROR: $svc is running. Stop it before restoring."
        exit 1
    fi
done

if [[ -d "$RESTORE_TO" && -n "$(ls -A "$RESTORE_TO" 2>/dev/null)" ]]; then
    log "ERROR: $RESTORE_TO is not empty. Move its contents away first (do not delete until the restore is verified)."
    exit 1
fi

read -r -p "Restore $WORK_DIR into $RESTORE_TO ? Type YES to continue: " ANSWER
[[ "$ANSWER" == "YES" ]] || { log "Restore cancelled."; exit 0; }

mkdir -p "$RESTORE_TO"
log "Copying back to $RESTORE_TO"
run --copy-back --target-dir="$WORK_DIR" --datadir="$RESTORE_TO"
chown -R mysql:mysql "$RESTORE_TO"
log "Restore finished. Check datadir in my.cnf points to $RESTORE_TO, then start MySQL and check the error log."
