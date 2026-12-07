#!/bin/bash
# mongodump_backup.sh
#
# Purpose : Take a compressed, point-in-time mongodump archive of a replica set and delete archives older than N days.
# Tested  : Written for MongoDB Database Tools 100.x against MongoDB 4.4 and later; test on your version before relying on it.
# Changes : Writes an archive and a log file, and DELETES this script's own old archives and logs in BACKUP_DIR.
# Usage   : MONGO_HOST="<REPLSET_NAME>/<NODE1_FQDN>:27017,<NODE2_FQDN>:27017" MONGO_USER=<BACKUP_USER> \
#             BACKUP_DIR=<BACKUP_DIR> ./mongodump_backup.sh
#           Optional environment: MONGO_CONFIG, DAYS_TO_KEEP.
#           The user needs the built-in "backup" role.
#           The credential lives in a tools config file readable only by its owner (chmod 600),
#           never on the command line where "ps" would show it. File content, one line:
#             password: "<DB_PASSWORD>"
#
# Author  : Mohamed Abouhashem

set -euo pipefail
umask 077                       # a dump contains all the data: keep it private

MONGO_HOST="${MONGO_HOST:?Set MONGO_HOST, e.g. <REPLSET_NAME>/<NODE_FQDN>:27017}"
MONGO_USER="${MONGO_USER:?Set MONGO_USER}"
BACKUP_DIR="${BACKUP_DIR:?Set BACKUP_DIR}"
MONGO_CONFIG="${MONGO_CONFIG:-$HOME/.mongodump.yaml}"
DAYS_TO_KEEP="${DAYS_TO_KEEP:-7}"

[[ -r "${MONGO_CONFIG}" ]] || { echo "Cannot read ${MONGO_CONFIG}" >&2; exit 1; }
[[ "$(stat -c %a "${MONGO_CONFIG}")" =~ ^[46]00$ ]] || { echo "Run: chmod 600 ${MONGO_CONFIG}" >&2; exit 1; }

STAMP="$(date +%F_%H%M%S)"
ARCHIVE="${BACKUP_DIR}/mongo_full_${STAMP}.archive.gz"
LOG="${BACKUP_DIR}/mongo_full_${STAMP}.log"

mkdir -p "${BACKUP_DIR}"
trap 'rm -f "${ARCHIVE}.part"' EXIT

# --oplog        : captures writes made during the dump, giving one consistent point in time.
#                  Works only for a whole-deployment dump of a replica set (no --db / --collection).
# secondaryPreferred : keeps the read load off the primary when a secondary is available.
if ! mongodump \
        --host="${MONGO_HOST}" \
        --username="${MONGO_USER}" \
        --authenticationDatabase=admin \
        --config="${MONGO_CONFIG}" \
        --readPreference=secondaryPreferred \
        --oplog \
        --gzip \
        --archive="${ARCHIVE}.part" > "${LOG}" 2>&1; then
    echo "$(date '+%F %T') backup FAILED, see ${LOG}" >&2
    exit 1
fi

# Catches truncated or corrupt files. It does not replace a periodic restore test.
gzip -t "${ARCHIVE}.part"
mv "${ARCHIVE}.part" "${ARCHIVE}"

# Retention runs only after a good backup, so failures never eat the history.
find "${BACKUP_DIR}" -maxdepth 1 -type f \
     \( -name 'mongo_full_*.archive.gz' -o -name 'mongo_full_*.log' \) \
     -mtime +"${DAYS_TO_KEEP}" -print -delete

echo "$(date '+%F %T') backup OK: ${ARCHIVE} ($(du -h "${ARCHIVE}" | cut -f1))"

# -----------------------------------------------------------------------------
# Restore examples. WARNING: they write into the target deployment; --drop first
# removes each collection that is being restored. Check the target host twice.
#
# Whole deployment, replayed to the end of the dump:
#   mongorestore --host=<TARGET_HOST> --username=<ADMIN_USER> --authenticationDatabase=admin \
#       --gzip --archive=<ARCHIVE_FILE> --oplogReplay
#
# One database, restored under a new name (the oplog is not replayed):
#   mongorestore --host=<TARGET_HOST> --username=<ADMIN_USER> --authenticationDatabase=admin \
#       --gzip --archive=<ARCHIVE_FILE> --nsInclude='<DB_NAME>.*' \
#       --nsFrom='<DB_NAME>.*' --nsTo='<NEW_DB_NAME>.*'
#
# Single collection as JSON (a data export, not a backup: BSON types and indexes
# are not fully preserved):
#   mongoexport --host=<MONGO_HOST> --username=<DB_USER> --authenticationDatabase=admin \
#       --db=<DB_NAME> --collection=<COLLECTION> --query='{"<FIELD>": "<VALUE>"}' --out=<FILE>.json
#   mongoimport --host=<TARGET_HOST> --username=<DB_USER> --authenticationDatabase=admin \
#       --db=<DB_NAME> --collection=<COLLECTION> --file=<FILE>.json
