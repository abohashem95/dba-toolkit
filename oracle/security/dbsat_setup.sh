#!/bin/bash
#
# dbsat_setup.sh
#
# Purpose : Creates the least-privilege collection user for Oracle Database Security Assessment Tool (DBSAT) and runs a collect + report cycle.
# Tested  : Oracle 19c, Linux (Oracle Linux 8), DBSAT 3.x with Python 3.8+
# Changes : Creates a database user <DBSAT_USER> (step 1, run manually in SQL*Plus). Writes DBSAT output files under <DBSAT_OUT_DIR>.
# Usage   : 1) Run the SQL block below as SYSDBA (it is printed by: ./dbsat_setup.sh --print-sql)
#           2) DBSAT_USER=<DBSAT_USER> TNS_ALIAS=<TNS_ALIAS> DBSAT_HOME=<DBSAT_HOME> ./dbsat_setup.sh
#           The collection password is prompted for and never stored.
#
# Author  : Mohamed Abouhashem

set -euo pipefail

DBSAT_USER="${DBSAT_USER:-dbsat_user}"
TNS_ALIAS="${TNS_ALIAS:?set TNS_ALIAS (service or tns alias of the database to assess)}"
DBSAT_HOME="${DBSAT_HOME:?set DBSAT_HOME (folder where the DBSAT zip was extracted)}"
DBSAT_OUT_DIR="${DBSAT_OUT_DIR:-$PWD}"
OUT_NAME="${OUT_NAME:-${TNS_ALIAS}_dbsat}"

print_sql() {
cat <<SQL
-- Run as SYSDBA in the database (or PDB) to be assessed.
-- Choose the password interactively; do not keep it in a script.
CREATE USER ${DBSAT_USER} IDENTIFIED BY "<CHOOSE_A_STRONG_PASSWORD>";

-- If Database Vault is enabled, connect as the DV account manager for this statement.
GRANT CREATE SESSION TO ${DBSAT_USER};
GRANT SELECT_CATALOG_ROLE TO ${DBSAT_USER};
GRANT SELECT ON sys.registry\$history TO ${DBSAT_USER};
GRANT SELECT ON sys.dba_users_with_defpwd TO ${DBSAT_USER};
GRANT SELECT ON audsys.aud\$unified TO ${DBSAT_USER};
GRANT AUDIT_VIEWER TO ${DBSAT_USER};
-- Needed to read privilege-capture views (sys.dba_priv_captures, sys.priv_capture\$, sys.capture_run_log\$).
GRANT CAPTURE_ADMIN TO ${DBSAT_USER};
-- If Database Vault is enabled, connect as DV_OWNER for this statement.
GRANT DV_SECANALYST TO ${DBSAT_USER};

-- When the assessment is finished:
-- DROP USER ${DBSAT_USER} CASCADE;
SQL
}

if [[ "${1:-}" == "--print-sql" ]]; then
  print_sql
  exit 0
fi

# DBSAT needs Python 3; check before doing anything else.
command -v python3 >/dev/null || { echo "python3 not found (e.g. dnf install -y python38 zip unzip)"; exit 1; }
python3 --version

cd "$DBSAT_HOME"
./dbsat >/dev/null 2>&1 || true   # prints usage; confirms the launcher is present
[[ -x ./dbsat ]] || { echo "dbsat launcher not found in $DBSAT_HOME"; exit 1; }

# Collect: the tool prompts for the password of ${DBSAT_USER}.
./dbsat collect "${DBSAT_USER}@${TNS_ALIAS}" "${DBSAT_OUT_DIR}/${OUT_NAME}"

# Report: produces HTML/Excel/text/JSON reports next to the collection file.
# Add a -g <file> option here if you want to map findings to a regulation.
./dbsat report "${DBSAT_OUT_DIR}/${OUT_NAME}"

echo "Done. Review the reports in ${DBSAT_OUT_DIR}. They describe your security posture: store them securely."
