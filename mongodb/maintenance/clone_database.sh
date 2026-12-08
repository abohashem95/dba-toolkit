#!/bin/bash
# clone_database.sh
#
# Purpose : Copy a MongoDB database to a new name on the same deployment, including indexes, without an intermediate file.
# Tested  : Written for MongoDB Database Tools 100.x against MongoDB 4.4 and later; test on your version before relying on it.
# Changes : CREATES the target database and writes into it. Asks for confirmation first. Never drops anything.
# Usage   : MONGO_HOST="<REPLSET_NAME>/<NODE_FQDN>:27017" MONGO_USER=<DB_USER> ./clone_database.sh <SOURCE_DB> <TARGET_DB>
#           Optional environment: MONGO_CONFIG (owner-only tools config file holding the credential,
#           see mongodump_backup.sh; default $HOME/.mongodump.yaml).
#           The user needs read on the source and readWrite plus dbAdmin on the target.
#
# Author  : Mohamed Abouhashem

set -euo pipefail

SOURCE_DB="${1:?Usage: $0 <SOURCE_DB> <TARGET_DB>}"
TARGET_DB="${2:?Usage: $0 <SOURCE_DB> <TARGET_DB>}"
MONGO_HOST="${MONGO_HOST:?Set MONGO_HOST}"
MONGO_USER="${MONGO_USER:?Set MONGO_USER}"
MONGO_CONFIG="${MONGO_CONFIG:-$HOME/.mongodump.yaml}"

[[ -r "${MONGO_CONFIG}" ]] || { echo "Cannot read ${MONGO_CONFIG}" >&2; exit 1; }

# Guard rails: never copy onto itself, never write into a system database.
[[ "${SOURCE_DB}" != "${TARGET_DB}" ]] || { echo "Source and target must differ." >&2; exit 1; }
case "${TARGET_DB}" in
    admin|local|config) echo "Refusing to write into system database ${TARGET_DB}." >&2; exit 1 ;;
esac
[[ "${SOURCE_DB}${TARGET_DB}" =~ ^[A-Za-z0-9_-]+$ ]] || { echo "Use letters, digits, _ or - in database names." >&2; exit 1; }

cat <<EOF
Deployment : ${MONGO_HOST}
Copy       : ${SOURCE_DB}  ->  ${TARGET_DB}
Check free disk space first: the copy needs roughly as much room as the source.
The target should not exist yet. Writes made to the source during the copy may be only partly included.
EOF
read -r -p "Type the target database name to continue: " ANSWER
[[ "${ANSWER}" == "${TARGET_DB}" ]] || { echo "Cancelled."; exit 1; }

AUTH=(--host="${MONGO_HOST}" --username="${MONGO_USER}" --authenticationDatabase=admin --config="${MONGO_CONFIG}")

# A server-side dump piped straight into restore keeps BSON types and rebuilds indexes,
# which a document-by-document insert loop in the shell would not do.
# --stopOnError makes a collision with existing data fail loudly instead of merging silently.
# pipefail (set above) reports a failure on either side of the pipe.
mongodump "${AUTH[@]}" --db="${SOURCE_DB}" --archive \
  | mongorestore "${AUTH[@]}" --archive \
        --nsInclude="${SOURCE_DB}.*" \
        --nsFrom="${SOURCE_DB}.*" \
        --nsTo="${TARGET_DB}.*" \
        --stopOnError

echo "$(date '+%F %T') copy finished: ${SOURCE_DB} -> ${TARGET_DB}"
echo "Users and roles of ${SOURCE_DB} are not copied. Compare counts before using the copy:"
echo "  db.getSiblingDB('${TARGET_DB}').getCollectionNames().forEach(c => print(c, db.getSiblingDB('${TARGET_DB}').getCollection(c).countDocuments()))"
