#!/bin/bash
#
# rman_full_backup.sh
#
# Purpose : Takes an online RMAN backup to disk of the whole database or one PDB, with archived logs, control file and SPFILE.
# Tested  : Written for 19c on Linux (run on a test system first)
# Changes : Writes backup pieces and a log file to BACKUP_DIR. Deletes nothing.
# Usage   : ORACLE_SID=<ORACLE_SID> ORACLE_HOME=<ORACLE_HOME> BACKUP_DIR=<BACKUP_DIR> ./rman_full_backup.sh [--pdb <PDB_NAME>] [--validate]
#
# Options
#   --pdb <PDB_NAME>  back up one pluggable database instead of everything
#   --validate        afterwards, read the backups and check they can be restored
#   CHANNELS          environment variable, parallel disk channels (default 2)
#   MAX_PIECE_SIZE    environment variable, size limit per piece (default 10G)
#
# Notes
#   - The database must be in ARCHIVELOG mode.
#   - Connects to the root with OS authentication, so no password is needed.
#     Archived logs cannot be backed up from a connection made to a PDB.
#   - Old backups are not removed. Pair this with a retention policy and
#     DELETE OBSOLETE, or BACKUP_DIR will fill up.
#   - A backup on the database server does not survive losing that server.
#     Copy BACKUP_DIR somewhere else.
#
# Author  : Mohamed Abouhashem

set -euo pipefail

: "${ORACLE_SID:?set ORACLE_SID}"
: "${ORACLE_HOME:?set ORACLE_HOME}"
: "${BACKUP_DIR:?set BACKUP_DIR}"
CHANNELS="${CHANNELS:-2}"
MAX_PIECE_SIZE="${MAX_PIECE_SIZE:-10G}"
export ORACLE_SID ORACLE_HOME PATH="$ORACLE_HOME/bin:$PATH"
export NLS_DATE_FORMAT='YYYY-MM-DD HH24:MI:SS'   # readable times in the RMAN log

PDB=""
VALIDATE=0
while [[ $# -gt 0 ]]; do
  case "$1" in
    --pdb)      PDB="${2:?--pdb needs a name}"; shift 2 ;;
    --validate) VALIDATE=1; shift ;;
    *)          echo "Unknown option: $1" >&2; exit 2 ;;
  esac
done

# These values end up inside RMAN commands, so accept only what is expected.
[[ -z "$PDB" || "$PDB" =~ ^[A-Za-z][A-Za-z0-9_]*$ ]] || { echo "Invalid PDB name: $PDB" >&2; exit 2; }
[[ "$CHANNELS" =~ ^[1-9][0-9]*$ ]]                   || { echo "Invalid CHANNELS: $CHANNELS" >&2; exit 2; }
[[ "$MAX_PIECE_SIZE" =~ ^[1-9][0-9]*[KMG]$ ]]        || { echo "Invalid MAX_PIECE_SIZE: $MAX_PIECE_SIZE" >&2; exit 2; }
[[ -d "$BACKUP_DIR" && -w "$BACKUP_DIR" ]]           || { echo "Not a writable directory: $BACKUP_DIR" >&2; exit 2; }

if [[ -n "$PDB" ]]; then
  TARGET="PLUGGABLE DATABASE $PDB"
  LABEL="$PDB"
else
  TARGET="DATABASE"
  LABEL="full"
fi

ALLOCATE=""
for ((i = 1; i <= CHANNELS; i++)); do
  ALLOCATE+="  ALLOCATE CHANNEL d$i DEVICE TYPE DISK MAXPIECESIZE $MAX_PIECE_SIZE;"$'\n'
done

VALIDATE_CMD=""
if [[ "$VALIDATE" -eq 1 ]]; then
  # Reads every block of the backup pieces but writes no datafiles.
  VALIDATE_CMD="RESTORE $TARGET VALIDATE;"
fi

LOG_FILE="$BACKUP_DIR/rman_${ORACLE_SID}_${LABEL}_$(date +%Y%m%d_%H%M%S).log"

# PLUS ARCHIVELOG switches the log before and after, so the backup holds all
# the redo needed to make the datafiles consistent. The control file goes last
# so that it already knows about the pieces written before it.
# RMAN returns non-zero on error; pipefail keeps that status through tee.
rman target / <<RMAN_EOF | tee "$LOG_FILE"
RUN {
${ALLOCATE}
  BACKUP
    FORMAT '${BACKUP_DIR}/%d_${LABEL}_%T_%U'
    ${TARGET}
    PLUS ARCHIVELOG
    FORMAT '${BACKUP_DIR}/%d_arch_%T_%U';
  BACKUP CURRENT CONTROLFILE FORMAT '${BACKUP_DIR}/%d_ctl_%T_%U';
  BACKUP SPFILE FORMAT '${BACKUP_DIR}/%d_spfile_%T_%U';
}
${VALIDATE_CMD}
EXIT;
RMAN_EOF

echo "Backup finished. Log: $LOG_FILE"
