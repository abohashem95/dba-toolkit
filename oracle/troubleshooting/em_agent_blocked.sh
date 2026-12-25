#!/bin/bash
#
# em_agent_blocked.sh
#
# Purpose : Recovers an Enterprise Manager Cloud Control agent that is blocked or not uploading (clear state, re-upload, raise incoming connection limit).
# Tested  : EM Cloud Control 13.5 agent, Linux
# Changes : Stops and restarts the agent, clears its pending state files, and optionally changes the MaxInComingConnections agent property.
# Usage   : AGENT_HOME=<AGENT_HOME> ./em_agent_blocked.sh [--raise-connections <N>]
#           AGENT_HOME is the agent home that contains bin/emctl.
#
# Author  : Mohamed Abouhashem

set -uo pipefail

AGENT_HOME="${AGENT_HOME:?set AGENT_HOME to the EM agent home (the folder with bin/emctl)}"
EMCTL="$AGENT_HOME/bin/emctl"
[[ -x "$EMCTL" ]] || { echo "emctl not found at $EMCTL"; exit 1; }

echo "== Status before"
"$EMCTL" status agent

# Typical error that leads here:
#   EMD upload error: The agent is running but is currently not ready to accept client requests
# It means the agent is busy or has too many pending connections.
# First try resynchronisation from the console:
#   Setup > Manage Cloud Control > Agents > <agent> > Resynchronize Agent

if [[ "${1:-}" == "--raise-connections" ]]; then
  N="${2:?give a number, for example 150}"
  # Lets the agent accept more concurrent incoming connections. Raise gradually and watch memory.
  "$EMCTL" setproperty agent -allow_new -name MaxInComingConnections -value "$N"
fi

echo "== Restarting agent and clearing state"
"$EMCTL" stop agent
"$EMCTL" clearstate agent    # removes pending state files, not the agent configuration
"$EMCTL" start agent
"$EMCTL" upload agent        # forces upload of pending data to the OMS

echo "== Status after"
"$EMCTL" status agent
