#!/bin/bash
#
# create_log_reader_account.sh
#
# Purpose : Create a key-only Linux account that can read one database log directory, for a central log collector.
# Tested  : Syntax checked with bash -n; written for RHEL 8 / 9 with ACL support (xfs, ext4).
# Changes : Creates an OS user, adds read ACLs on the log directory and file, installs one SSH public key.
# Usage   : sudo ./create_log_reader_account.sh <LOG_FILE> <PUBLIC_KEY_FILE> [USER] [COLLECTOR_ADDRESS]
#           On the collector, create the key pair once and copy only the .pub file to the database server:
#             ssh-keygen -t ed25519 -f ~/.ssh/id_ed25519_logreader
#
# Author  : Mohamed Abouhashem

# Why ACLs: the log keeps its owner and group, so the database is not affected,
# and the collector gets read access to nothing else.
#
# Note: the default ACL makes NEW files in the log directory readable too (so log
# rotation keeps working). Do not use this on a directory that also holds data
# files, keys or anything else the collector must not see.

set -euo pipefail

if [ "$#" -lt 2 ]; then
    echo "Usage: $0 <LOG_FILE> <PUBLIC_KEY_FILE> [USER] [COLLECTOR_ADDRESS]" >&2
    exit 1
fi

LOG_FILE="$1"
KEY_FILE="$2"
READER="${3:-logreader}"
COLLECTOR="${4:-}"

[ "$(id -u)" -eq 0 ] || { echo "Run as root." >&2; exit 1; }
[ -f "$LOG_FILE" ]   || { echo "Log file not found: $LOG_FILE" >&2; exit 1; }
[ -f "$KEY_FILE" ]   || { echo "Public key file not found: $KEY_FILE" >&2; exit 1; }
command -v setfacl > /dev/null || { echo "setfacl not found (install the acl package)." >&2; exit 1; }
ssh-keygen -l -f "$KEY_FILE" > /dev/null || { echo "Not a valid public key: $KEY_FILE" >&2; exit 1; }

LOG_DIR="$(dirname "$(readlink -f "$LOG_FILE")")"

# 1. Account without a usable password
if ! id "$READER" > /dev/null 2>&1; then
    useradd --create-home --shell /bin/bash "$READER"
    passwd -l "$READER" > /dev/null
fi

# 2. Read access: enter and list the directory, read the current and future files
setfacl -m "u:${READER}:rx" "$LOG_DIR"
setfacl -d -m "u:${READER}:r" "$LOG_DIR"
setfacl -m "u:${READER}:r" "$LOG_FILE"

# 3. SSH key. "restrict" turns off forwarding and terminal allocation.
OPTIONS="restrict"
if [ -n "$COLLECTOR" ]; then
    OPTIONS="restrict,from=\"${COLLECTOR}\""
fi

HOME_DIR="$(getent passwd "$READER" | cut -d: -f6)"
GROUP="$(id -gn "$READER")"
install -d -m 700 -o "$READER" -g "$GROUP" "${HOME_DIR}/.ssh"
AUTH_KEYS="${HOME_DIR}/.ssh/authorized_keys"
touch "$AUTH_KEYS"

KEY_BODY="$(awk '{print $2; exit}' "$KEY_FILE")"
if ! grep -qF "$KEY_BODY" "$AUTH_KEYS"; then
    printf '%s %s\n' "$OPTIONS" "$(head -n 1 "$KEY_FILE")" >> "$AUTH_KEYS"
fi
chown "$READER:$GROUP" "$AUTH_KEYS"
chmod 600 "$AUTH_KEYS"
command -v restorecon > /dev/null && restorecon -R "${HOME_DIR}/.ssh"

# 4. Prove it works. A parent directory without execute permission is the usual reason it does not.
if runuser -u "$READER" -- head -c 1 "$LOG_FILE" > /dev/null; then
    echo "OK: $READER can read $LOG_FILE"
else
    echo "FAILED: $READER cannot read $LOG_FILE. Check each level of the path:" >&2
    namei -l "$LOG_FILE" >&2
    echo "Add traverse permission where it is missing: setfacl -m u:${READER}:x <DIRECTORY>" >&2
    exit 1
fi

# If the database creates new logs with mode 600, the ACL mask hides them from the reader:
# configure the database or logrotate to create logs with mode 640.
