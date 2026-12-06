#!/bin/bash
# upgrade_container_image.sh
#
# Purpose : Upgrade a container to a new image tag after backing up its data volume, keeping the old container for rollback.
# Tested  : Docker Engine on Linux; the usage example is the official Jenkins image.
# Changes : Pulls images, writes a volume archive to BACKUP_DIR, stops and renames the old container, starts a new one.
# Usage   : BACKUP_DIR=<BACKUP_DIR> ./upgrade_container_image.sh <CONTAINER> <NEW_IMAGE:TAG> <VOLUME> <MOUNT_PATH> [docker run options]
#           e.g. BACKUP_DIR=<BACKUP_DIR> ./upgrade_container_image.sh jenkins jenkins/jenkins:lts-jdk21 \
#                    jenkins_home /var/jenkins_home -p 8082:8080 -p 50000:50000
#           Repeat every -p, -e, --network and extra -v option of the old container:
#           they are not copied automatically. Check them with: docker inspect <CONTAINER>
#
# Author  : Mohamed Abouhashem

set -euo pipefail

if [ "$#" -lt 4 ]; then
    echo "Usage: $0 <CONTAINER> <NEW_IMAGE:TAG> <VOLUME> <MOUNT_PATH> [docker run options]" >&2
    exit 1
fi
CONTAINER="$1"; IMAGE="$2"; VOLUME="$3"; MOUNT_PATH="$4"
shift 4

BACKUP_DIR="${BACKUP_DIR:?Set BACKUP_DIR to an absolute path}"
STAMP="$(date +%F_%H%M%S)"
OLD_NAME="${CONTAINER}_old_${STAMP}"

docker inspect --type container "${CONTAINER}" > /dev/null   # fail early on a wrong name
docker volume inspect "${VOLUME}" > /dev/null                # otherwise docker would create an empty one
mkdir -p "${BACKUP_DIR}"

# Pull while the old container is still serving.
docker pull "${IMAGE}"
docker pull alpine

read -r -p "Stop ${CONTAINER} and replace it with ${IMAGE}? Type YES: " answer
[ "${answer}" = "YES" ] || { echo "Aborted."; exit 1; }

docker stop "${CONTAINER}"

# Cold backup of the volume. An upgrade may convert data in place, so keeping the
# old container alone is not enough to roll back.
docker run --rm -v "${VOLUME}:/data:ro" -v "${BACKUP_DIR}:/backup" alpine \
    tar czf "/backup/${VOLUME}_${STAMP}.tar.gz" -C /data .

docker rename "${CONTAINER}" "${OLD_NAME}"
docker update --restart no "${OLD_NAME}" > /dev/null   # must not come back after a reboot

docker run -d --name "${CONTAINER}" --restart always -v "${VOLUME}:${MOUNT_PATH}" "$@" "${IMAGE}"

docker logs --tail 100 "${CONTAINER}"

cat <<MSG

Verify the application, then remove the old container: docker rm ${OLD_NAME}
Volume backup: ${BACKUP_DIR}/${VOLUME}_${STAMP}.tar.gz
Rollback: remove the new container, empty ${VOLUME} and restore the archive into it,
          rename ${OLD_NAME} back to ${CONTAINER} and start it.

Useful while checking:
  docker logs -f --tail 100 ${CONTAINER}
  docker exec -it ${CONTAINER} bash          # add -u root for a root shell
MSG

# Image clean-up, only after verification. "docker image prune" removes dangling images.
# WARNING: "docker system prune -a --volumes" also removes stopped containers (your
# rollback), all unused images and unused anonymous volumes. Do not run it blindly.
# docker image prune
