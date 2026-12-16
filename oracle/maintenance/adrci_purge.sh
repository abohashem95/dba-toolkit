#!/bin/bash
# adrci_purge.sh
#
# Purpose : Purge old ADR diagnostic data (alert, incident, trace, cdump, HM, log) for every ADR home of the current Oracle or Grid environment.
# Tested  : Oracle 19c on Linux
# Changes : Deletes diagnostic files older than the retention period through adrci purge.
# Usage   : Set ORACLE_BASE / ORACLE_HOME for the owner of the environment, then:
#           ./adrci_purge.sh [retention_days]      (default 7 days)
#           Run it once as the oracle user and once as the grid user.
#
# Author  : Mohamed Abouhashem

set -u

RETENTION_DAYS="${1:-7}"
RETENTION_MIN=$(( RETENTION_DAYS * 1440 ))       # adrci -age is in minutes
DIAG_DIR="${ORACLE_BASE:?ORACLE_BASE must be set}/diag"

size_mb() { du -sm "$DIAG_DIR" 2>/dev/null | awk '{print $1}'; }

echo "INFO: diag size before: $(size_mb) MB  ($DIAG_DIR)"

# "show homes" prints a header line first, keep only the ADR home paths
ADR_HOMES=$(adrci exec="show homes" | grep -v "ADR Homes:")

if [ -z "$ADR_HOMES" ]; then
  echo "WARN: no ADR homes found, nothing to purge"
  exit 0
fi

for home in $ADR_HOMES; do
  echo "INFO: purging $home (older than ${RETENTION_DAYS} days)"
  for type in ALERT INCIDENT TRACE CDUMP HM; do
    adrci exec="set homepath $home; purge -age $RETENTION_MIN -type $type"
  done
  # Plain "purge -age" covers the remaining ADR content such as the log directory
  adrci exec="set homepath $home; purge -age $RETENTION_MIN"
done

echo "INFO: diag size after : $(size_mb) MB"
echo "INFO: adrci purge finished at $(date '+%Y-%m-%d %H:%M:%S')"

# Typical scheduling (crontab of the oracle user), once a day at 02:00:
#   0 2 * * * /home/oracle/scripts/adrci_purge.sh 7 >> /tmp/adrci_purge.log 2>&1
#
# Note: listener.log is XML-rotated by the listener itself; purging the text
# listener.log needs a separate rotation job (not covered here).