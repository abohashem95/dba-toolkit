#!/bin/bash
#
# oracleasm_disks.sh
#
# Purpose : Lists, labels and removes ASMLib (oracleasm) disks on Linux, refusing partitions that already hold data.
# Tested  : 19c with ASMLib 2.x on RHEL / Oracle Linux 8
# Changes : list is read-only. label and delete change disk headers and need APPLY=yes.
# Usage   : As root:
#             ./oracleasm_disks.sh list
#             APPLY=yes ./oracleasm_disks.sh label <LABEL> <PARTITION>
#             APPLY=yes ./oracleasm_disks.sh delete <LABEL>
#
#           One-time setup on EVERY node (packages: oracleasm-support, oracleasmlib,
#           plus kmod-redhat-oracleasm on RHEL kernels):
#             oracleasm configure -i      # owner grid, group asmadmin, start on boot: y
#             oracleasm init
#           Label on ONE node only, then run "list" on the others to scan.
#
# Author  : Mohamed Abouhashem

set -euo pipefail

APPLY="${APPLY:-no}"
ORACLEASM="${ORACLEASM:-/usr/sbin/oracleasm}"

usage() {
    echo "Usage: $0 list | label <LABEL> <PARTITION> | delete <LABEL>" >&2
    exit 1
}

run() {
    if [[ "$APPLY" == "yes" ]]; then
        "$@"
    else
        printf 'DRY-RUN: %s\n' "$*"
    fi
}

[[ $EUID -eq 0 ]] || { echo "Run as root." >&2; exit 1; }
[[ -x "$ORACLEASM" ]] || { echo "oracleasm not found: $ORACLEASM" >&2; exit 1; }

case "${1:-}" in
list)
    "$ORACLEASM" scandisks
    "$ORACLEASM" listdisks
    ls -l /dev/oracleasm/disks
    ;;
label)
    [[ $# -eq 3 ]] || usage
    LABEL="$2" PART="$3"
    [[ -b "$PART" ]] || { echo "Not a block device: $PART" >&2; exit 1; }
    # Partition first (one partition per disk, starting at 1 MiB), so other
    # tools see the disk as used and do not initialise it by mistake.
    [[ "$(lsblk -dn -o TYPE "$PART")" == "part" ]] || { echo "$PART is not a partition." >&2; exit 1; }
    if [[ -n "$(wipefs -n "$PART")" ]]; then
        echo "Refusing: $PART already has a signature (file system, LVM or ASM)." >&2
        wipefs -n "$PART" >&2
        exit 1
    fi
    # An ASM header may be there without an ASMLib label (udev or AFD setups).
    if [[ "$(dd if="$PART" bs=1 skip=32 count=8 status=none | tr -d '\0')" == "ORCLDISK" ]]; then
        echo "Refusing: $PART carries an ASM disk header." >&2
        exit 1
    fi
    run "$ORACLEASM" createdisk "$LABEL" "$PART"
    run "$ORACLEASM" listdisks
    ;;
delete)
    [[ $# -eq 2 ]] || usage
    LABEL="$2"
    "$ORACLEASM" querydisk "$LABEL"
    # WARNING: deleting a disk that still belongs to a mounted disk group can
    # take the disk group and its databases down. First confirm in ASM:
    #   SELECT name, path, header_status, group_number FROM v$asm_disk;
    # header_status must be FORMER (or CANDIDATE), never MEMBER.
    if [[ "$APPLY" == "yes" ]]; then
        read -r -p "Type the label '$LABEL' again to delete it: " answer
        [[ "$answer" == "$LABEL" ]] || { echo "Aborted." >&2; exit 1; }
    fi
    run "$ORACLEASM" deletedisk "$LABEL"
    ;;
*)
    usage
    ;;
esac
