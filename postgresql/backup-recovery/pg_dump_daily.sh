#!/bin/bash
# pg_dump_daily.sh
#
# Purpose : Take a daily compressed pg_dump of one database and delete dumps older than N days.
# Tested  : PostgreSQL 15, 16, 17 on RHEL 8 / Rocky 8
# Changes : Writes a dump file and DELETES old dump files of the same database in BACKUP_DIR.
# Usage   : Run as the postgres OS user, e.g. from cron: 0 5 * * * /var/lib/pgsql/pg_dump_daily.sh <DB_NAME>
#           Optional environment: BACKUP_DIR, DAYS_TO_KEEP. Authentication uses peer auth or ~/.pgpass.
#
# Author  : Mohamed Abouhashem

set -euo pipefail

DATABASE="${1:?Usage: $0 <DB_NAME>}"
BACKUP_DIR="${BACKUP_DIR:-<BACKUP_DIR>}"
DAYS_TO_KEEP="${DAYS_TO_KEEP:-7}"

STAMP="$(date +%F_%H%M)"
OUTPUT_FILE="${BACKUP_DIR}/${DATABASE}_${STAMP}.dump"

mkdir -p "${BACKUP_DIR}"

# Custom format: compressed, and pg_restore can restore single objects or run in parallel.
# Dump to a temporary name first so a failed run never leaves a file that looks like a good backup.
pg_dump -Fc -d "${DATABASE}" -f "${OUTPUT_FILE}.part"
mv "${OUTPUT_FILE}.part" "${OUTPUT_FILE}"

# Sanity check: the archive must be readable.
pg_restore --list "${OUTPUT_FILE}" > /dev/null

# Retention: only touches dump files of this database.
find "${BACKUP_DIR}" -type f -name "${DATABASE}_*.dump" -mtime +"${DAYS_TO_KEEP}" -print -delete

echo "$(date '+%F %T') backup OK: ${OUTPUT_FILE}"

# Restore example (do NOT run blindly, it writes into the target database):
#   createdb <NEW_DB_NAME>
#   pg_restore -d <NEW_DB_NAME> --jobs 4 --no-owner <DUMP_FILE>
