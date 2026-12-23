#!/bin/bash
#
# archivelog_cleanup.sh
#
# Purpose : Deletes archived redo logs older than a retention window with RMAN, so the FRA / archive destination does not fill up.
# Tested  : Oracle 19c, Linux
# Changes : Deletes archived redo log files (RMAN DELETE ARCHIVELOG). Dry-run by default.
# Usage   : ORACLE_SID=<ORACLE_SID> ORACLE_HOME=<ORACLE_HOME> ./archivelog_cleanup.sh [--execute]
#           Cron example (every 2 hours, after the backup window is understood):
#             0 */2 * * * ORACLE_SID=<ORACLE_SID> ORACLE_HOME=<ORACLE_HOME> <SCRIPT_DIR>/archivelog_cleanup.sh --execute >> <LOG_DIR>/archivelog_cleanup.log 2>&1
#
# Author  : Mohamed Abouhashem

set -euo pipefail

: "${ORACLE_SID:?set ORACLE_SID}"
: "${ORACLE_HOME:?set ORACLE_HOME}"
RETENTION_DAYS="${RETENTION_DAYS:-1}"   # keep this many days of archived logs on disk
export ORACLE_SID ORACLE_HOME PATH="$ORACLE_HOME/bin:$PATH"

# WARNING: never delete archived logs that have not been backed up or that a
# standby still needs. "BACKED UP 1 TIMES TO DEVICE TYPE DISK" protects
# against the first case; with Data Guard also set
#   CONFIGURE ARCHIVELOG DELETION POLICY TO APPLIED ON ALL STANDBY;
# so RMAN refuses to remove logs the standby has not applied.
if [[ "${1:-}" == "--execute" ]]; then
  DELETE_CMD="DELETE NOPROMPT ARCHIVELOG ALL COMPLETED BEFORE 'SYSDATE-${RETENTION_DAYS}' BACKED UP 1 TIMES TO DEVICE TYPE DISK;"
else
  echo "Dry run: listing only. Pass --execute to delete."
  DELETE_CMD="LIST ARCHIVELOG ALL COMPLETED BEFORE 'SYSDATE-${RETENTION_DAYS}';"
fi

rman target / <<RMAN_EOF
${DELETE_CMD}
# Mark files that disappeared from disk as EXPIRED, then remove their records.
CROSSCHECK ARCHIVELOG ALL;
DELETE NOPROMPT EXPIRED ARCHIVELOG ALL;
EXIT;
RMAN_EOF
