#!/bin/bash
# n8n_container.sh
#
# Purpose : Run n8n in Docker with a persistent volume and automatic restart.
# Tested  : Official n8n image on Docker Engine; check the n8n release notes for your tag.
# Changes : Creates the Docker volume n8n_data (if missing) and a container named n8n.
# Usage   : N8N_VERSION=<N8N_VERSION> ./n8n_container.sh
#
# Author  : Mohamed Abouhashem

set -euo pipefail

N8N_VERSION="${N8N_VERSION:?Set N8N_VERSION to an explicit image tag}"

# Workflows, credentials and the encryption key live in this volume: back it up.
docker volume create n8n_data

# Published on loopback only. Put a TLS reverse proxy in front for remote access and
# keep N8N_SECURE_COOKIE at its default (true); disabling it allows the session
# cookie to travel over plain HTTP.
docker run -d \
    --name n8n \
    --restart unless-stopped \
    -p 127.0.0.1:5678:5678 \
    -e N8N_ENFORCE_SETTINGS_FILE_PERMISSIONS=true \
    -e N8N_RUNNERS_ENABLED=true \
    -v n8n_data:/home/node/.n8n \
    "docker.n8n.io/n8nio/n8n:${N8N_VERSION}"

docker logs --tail 20 n8n
