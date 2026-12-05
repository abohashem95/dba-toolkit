#!/bin/bash
# install_docker.sh
#
# Purpose : Install Docker Engine on a RHEL-family server, optionally on a custom data directory, and start it at boot.
# Tested  : RHEL-family Linux with dnf; confirm that the Docker repository supports your release.
# Changes : Adds the Docker CE repository, installs packages, may create /etc/docker/daemon.json, enables and restarts Docker.
# Usage   : sudo ./install_docker.sh
#           sudo DOCKER_DATA_ROOT=<DOCKER_DATA_DIR> ./install_docker.sh
#
# Author  : Mohamed Abouhashem

set -euo pipefail

[ "$(id -u)" -eq 0 ] || { echo "Run as root (sudo)." >&2; exit 1; }

DOCKER_DATA_ROOT="${DOCKER_DATA_ROOT:-}"
DAEMON_JSON=/etc/docker/daemon.json

# Check before installing anything, so a refusal leaves the server untouched.
if [ -n "${DOCKER_DATA_ROOT}" ] && [ -e "${DAEMON_JSON}" ]; then
    echo "${DAEMON_JSON} already exists; add \"data-root\" to it by hand." >&2
    exit 1
fi

dnf install -y dnf-plugins-core
dnf config-manager --add-repo https://download.docker.com/linux/centos/docker-ce.repo

# If this fails on a conflict with the distribution's runc or podman packages,
# review what would be removed before adding --allowerasing.
dnf install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

# Move images and volumes off the root file system. Do this at install time:
# changing data-root later leaves existing images and volumes in the old directory.
if [ -n "${DOCKER_DATA_ROOT}" ]; then
    mkdir -p "${DOCKER_DATA_ROOT}" /etc/docker
    cat > "${DAEMON_JSON}" <<JSON
{
  "data-root": "${DOCKER_DATA_ROOT}",
  "log-driver": "json-file",
  "log-opts": { "max-size": "100m", "max-file": "5" }
}
JSON
fi

systemctl enable docker
systemctl restart docker

docker --version
docker info --format 'Data root: {{.DockerRootDir}}'
