#!/usr/bin/env bash
#
# patroni_etcd_checks.sh
#
# Purpose : Quick health check of a Patroni cluster and its etcd DCS:
#           cluster members and roles, replication lag, etcd endpoint
#           health, DB size, and active alarms.
# Tested  : Patroni 3.x, etcd 3.5, PostgreSQL 14 - 17
# Changes : None by default. etcd compaction/defrag is only run with
#           --maintenance (see bottom of the script).
# Usage   : ./patroni_etcd_checks.sh [--maintenance]
#           PATRONI_CONFIG=/etc/patroni/patroni.yml ./patroni_etcd_checks.sh
#
# Author  : Mohamed Abouhashem

set -euo pipefail

PATRONI_CONFIG="${PATRONI_CONFIG:-/etc/patroni/patroni.yml}"
export ETCDCTL_API=3

if [[ ! -f "$PATRONI_CONFIG" && -f "${PATRONI_CONFIG%.yml}.yaml" ]]; then
    PATRONI_CONFIG="${PATRONI_CONFIG%.yml}.yaml"
fi

echo "=== Patroni cluster ($PATRONI_CONFIG) ==="
patronictl -c "$PATRONI_CONFIG" list
echo

echo "=== Patroni history (last failovers / switchovers) ==="
patronictl -c "$PATRONI_CONFIG" history | tail -n 10
echo

# Build the endpoint list from the etcd member list (client URLs).
ENDPOINTS=$(etcdctl member list -w simple | awk -F', ' '{print $5}' | paste -sd ',' -)

echo "=== etcd endpoint health ==="
etcdctl endpoint health --endpoints="$ENDPOINTS" -w table
echo

echo "=== etcd endpoint status (leader, DB size, raft index) ==="
etcdctl endpoint status --endpoints="$ENDPOINTS" -w table
echo

echo "=== etcd alarms (NOSPACE means the DB hit its quota) ==="
ALARMS=$(etcdctl alarm list --endpoints="$ENDPOINTS")
if [[ -z "$ALARMS" ]]; then echo "none"; else echo "$ALARMS"; fi
echo

if [[ "${1:-}" == "--maintenance" ]]; then
    # Compact old revisions, then defragment each member one at a time.
    # Defrag blocks the member briefly, so run it in a quiet period.
    echo "=== Maintenance: compact + defrag ==="
    REV=$(etcdctl endpoint status --endpoints="$ENDPOINTS" -w json \
          | grep -o '"revision":[0-9]*' | head -n 1 | grep -o '[0-9]*')
    etcdctl compact "$REV" --endpoints="$ENDPOINTS"
    for ep in ${ENDPOINTS//,/ }; do
        echo "defrag $ep"
        etcdctl defrag --endpoints="$ep"
    done
    if [[ -n "$ALARMS" ]]; then
        etcdctl alarm disarm --endpoints="$ENDPOINTS"
    fi
fi

# Service control, for reference:
#   systemctl status patroni
#   systemctl stop patroni     # stops PostgreSQL on this node too
#   systemctl start patroni
#   patronictl -c "$PATRONI_CONFIG" switchover   # planned leader change
