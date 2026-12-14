#!/bin/bash
#
# check_proxysql.sh
#
# Purpose : Health check for keepalived: exit 0 when ProxySQL is running and its admin port answers, 1 otherwise.
# Tested  : ProxySQL 2.x, keepalived 2.x on Linux
# Changes : None. Read-only.
# Usage   : Install as /etc/keepalived/check_proxysql.sh (chmod 750), then reference it from
#           a vrrp_script block in keepalived.conf. keepalived runs it every few seconds.
#
# Author  : Mohamed Abouhashem

# Admin interface port (ProxySQL default is 6032).
ADMIN_PORT="${PROXYSQL_ADMIN_PORT:-6032}"

# Exact process name match, so a script or editor with "proxysql" in its name does not count.
if ! pgrep -x proxysql > /dev/null; then
    echo "ProxySQL process is NOT running."
    exit 1
fi

# The process can be alive but stuck; make sure the admin port still accepts connections.
if ! timeout 2 bash -c "exec 3<>/dev/tcp/127.0.0.1/${ADMIN_PORT}" 2> /dev/null; then
    echo "ProxySQL is running but admin port ${ADMIN_PORT} does not answer."
    exit 1
fi

echo "ProxySQL is running."
exit 0
