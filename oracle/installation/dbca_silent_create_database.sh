#!/bin/bash
#
# dbca_silent_create_database.sh
#
# Purpose : Creates an Oracle database silently with DBCA: multitenant CDB or non-CDB, on ASM (RAC) or on a file system.
# Tested  : Oracle 19c, Linux
# Changes : Creates a new database (files, instance, listener registration). Does nothing until the MODE is chosen.
# Usage   : Edit the variables below, then run as the oracle OS user:
#             MODE=cdb-fs   ./dbca_silent_create_database.sh
#             MODE=cdb-rac  ./dbca_silent_create_database.sh
#             MODE=noncdb-fs ./dbca_silent_create_database.sh
#           The SYS/SYSTEM password is prompted, never stored in the script.
#
# Author  : Mohamed Abouhashem

set -euo pipefail

: "${ORACLE_HOME:?set ORACLE_HOME}"
export PATH="$ORACLE_HOME/bin:$PATH"

DB_NAME="${DB_NAME:-<DB_NAME>}"
SID="${SID:-$DB_NAME}"
DATA_DIR="${DATA_DIR:-<DATA_DIR>}"              # file-system mode only
NODE_LIST="${NODE_LIST:-<NODE1>,<NODE2>}"       # RAC mode only
DATA_DG="${DATA_DG:-+DATA}"                     # ASM disk groups, RAC mode
FRA_DG="${FRA_DG:-+FRA}"
REDO_MB="${REDO_MB:-1024}"
MODE="${MODE:?set MODE to cdb-fs, cdb-rac or noncdb-fs}"

read -r -s -p "SYS/SYSTEM password: " DB_PASSWORD
echo

# Options shared by every mode. AL32UTF8 is the recommended character set for
# new databases; it cannot be changed cheaply later.
COMMON=(
  -silent -createDatabase
  -gdbName "$DB_NAME" -sid "$SID"
  -templateName General_Purpose.dbc
  -sysPassword "$DB_PASSWORD" -systemPassword "$DB_PASSWORD"
  -characterSet AL32UTF8 -nationalCharacterSet AL16UTF16
  -databaseType MULTIPURPOSE
  -useOMF true
  -redoLogFileSize "$REDO_MB"
  -emConfiguration NONE
)

# -ignorePreReqs is deliberately NOT used: fix the failed prerequisite instead.
case "$MODE" in
  cdb-fs)
    dbca "${COMMON[@]}" -createAsContainerDatabase true \
         -storageType FS -datafileDestination "$DATA_DIR" ;;
  noncdb-fs)
    dbca "${COMMON[@]}" -createAsContainerDatabase false \
         -storageType FS -datafileDestination "$DATA_DIR" ;;
  cdb-rac)
    dbca "${COMMON[@]}" -createAsContainerDatabase true \
         -databaseConfigType RAC -nodelist "$NODE_LIST" \
         -storageType ASM -diskGroupName "$DATA_DG" \
         -recoveryGroupName "$FRA_DG" -recoveryAreaDestination "$FRA_DG" ;;
  *) echo "Unknown MODE: $MODE" >&2; exit 1 ;;
esac

unset DB_PASSWORD
