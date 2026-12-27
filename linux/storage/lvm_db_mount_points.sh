#!/bin/bash
#
# lvm_db_mount_points.sh
#
# Purpose : Creates or extends LVM-backed XFS mount points for database software, data and backups.
# Tested  : RHEL / Oracle Linux 8
# Changes : Creates physical volumes, volume groups, logical volumes, XFS file systems and /etc/fstab entries. Dry run by default.
# Usage   : As root:
#             ./lvm_db_mount_points.sh create <DISK> <VG> <LV> <MOUNT_DIR> [EXTENTS]
#             ./lvm_db_mount_points.sh extend <DISK> <VG> <LV>
#           Add APPLY=yes in front to run the commands. EXTENTS defaults to 100%FREE.
#           Example, two volumes on one disk:
#             APPLY=yes ./lvm_db_mount_points.sh create /dev/sdX vgora lvgrid /grid 50%FREE
#             APPLY=yes ./lvm_db_mount_points.sh create /dev/sdX vgora lvora  /oracle
#
# Author  : Mohamed Abouhashem

set -euo pipefail

APPLY="${APPLY:-no}"

usage() {
    echo "Usage: $0 create <DISK> <VG> <LV> <MOUNT_DIR> [EXTENTS] | extend <DISK> <VG> <LV>" >&2
    exit 1
}

run() {
    if [[ "$APPLY" == "yes" ]]; then
        "$@"
    else
        printf 'DRY-RUN: %s\n' "$*"
    fi
}

# A disk is accepted only when it is blank, or is already a PV of the target VG.
# This is what stops a typo in the device name from destroying data.
check_disk() {
    local disk="$1" vg="$2" current_vg
    [[ -b "$disk" ]] || { echo "Not a block device: $disk" >&2; exit 1; }

    current_vg="$(pvs --noheadings -o vg_name "$disk" 2>/dev/null | tr -d ' ' || true)"
    if [[ "$current_vg" == "$vg" ]]; then
        DISK_IN_VG=yes
        return
    fi
    DISK_IN_VG=no

    if [[ -n "$(wipefs -n "$disk")" ]] || (( $(lsblk -n -o NAME "$disk" | wc -l) > 1 )); then
        echo "Refusing: $disk has a signature, partitions or holders. Check 'lsblk -f $disk'." >&2
        exit 1
    fi
}

[[ $# -ge 4 ]] || usage
ACTION="$1" DISK="$2" VG="$3" LV="$4"
[[ "$APPLY" != "yes" || $EUID -eq 0 ]] || { echo "Run as root." >&2; exit 1; }

case "$ACTION" in
create)
    [[ $# -ge 5 ]] || usage
    MOUNT_DIR="$5"
    EXTENTS="${6:-100%FREE}"
    check_disk "$DISK" "$VG"

    if [[ "$DISK_IN_VG" == "no" ]]; then
        run pvcreate "$DISK"
        if vgs "$VG" >/dev/null 2>&1; then
            run vgextend "$VG" "$DISK"
        else
            run vgcreate "$VG" "$DISK"
        fi
    fi

    lvs "$VG/$LV" >/dev/null 2>&1 || run lvcreate -n "$LV" -l "$EXTENTS" "$VG"

    # Never reformat: mkfs runs only when the volume has no file system yet.
    [[ -n "$(blkid -o value -s TYPE "/dev/$VG/$LV" 2>/dev/null || true)" ]] || run mkfs.xfs "/dev/$VG/$LV"

    run mkdir -p "$MOUNT_DIR"
    if ! awk -v m="$MOUNT_DIR" '$1 !~ /^#/ && $2 == m {found=1} END {exit !found}' /etc/fstab; then
        run cp -p /etc/fstab "/etc/fstab.$(date +%Y%m%d_%H%M%S)"
        run sh -c "echo '/dev/$VG/$LV $MOUNT_DIR xfs defaults 0 0' >> /etc/fstab"
    fi
    # Mounting through fstab proves the new entry works before the next reboot.
    mountpoint -q "$MOUNT_DIR" || run mount "$MOUNT_DIR"
    run df -h "$MOUNT_DIR"
    ;;
extend)
    check_disk "$DISK" "$VG"
    if [[ "$DISK_IN_VG" == "no" ]]; then
        run pvcreate "$DISK"
        run vgextend "$VG" "$DISK"
    fi
    # -r grows the file system together with the volume (online for XFS).
    run lvextend -r -l +100%FREE "/dev/$VG/$LV"
    ;;
*)
    usage
    ;;
esac

# Removing a volume destroys its data, so it is intentionally not automated.
# After a verified backup: umount, delete the fstab line, then lvremove and vgremove.
