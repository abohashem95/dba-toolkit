/*
 * asm_add_drop_disk_runbook.sql
 *
 * Purpose : Runbook of the statements to add disks to, or drop a disk from, an ASM disk group and control the rebalance.
 * Tested  : 19c (syntax per Oracle documentation, run on a test system first)
 * Changes : Changes disk group layout. Every change statement is commented out on purpose.
 * Usage   : Read it, edit the placeholders, then run the statements one at a time as SYSASM.
 *
 * Author  : Mohamed Abouhashem
 */

-- Step 0. OS side (as root, per platform). The disk devices must be owned by the
-- grid owner and the ASM admin group with mode 660, for example:
--   chown grid:asmadmin <DISK_DEVICE>
--   chmod 660 <DISK_DEVICE>

-- Step 1. Check current space and which disks are free (CANDIDATE / PROVISIONED).
@asm_diskgroup_space.sql
@asm_disks_overview.sql

-- Step 2. Add disks. Rebalance starts automatically.
-- WARNING: a wrong path can destroy a disk that is in use elsewhere. Confirm
-- HEADER_STATUS is CANDIDATE or PROVISIONED first.
-- ALTER DISKGROUP <DISKGROUP> ADD DISK '<DISK_DEVICE_1>', '<DISK_DEVICE_2>' REBALANCE POWER 4;

-- Step 3. Change the speed of a running rebalance (power 0-11; higher means more I/O load).
-- ALTER DISKGROUP <DISKGROUP> REBALANCE POWER 4;

-- Step 4. Watch it.
@asm_rebalance_status.sql

-- Drop a disk (data is moved off it first; do not remove the device from the OS
-- until the rebalance has finished and the disk shows as FORMER or CANDIDATE).
-- Make sure the remaining disks have enough free space for the data.
-- ALTER DISKGROUP <DISKGROUP> DROP DISK <DISK_NAME>;

-- Drop a whole disk group (DESTROYS ALL DATA IN IT). Dismount it on every node first.
-- ALTER DISKGROUP <DISKGROUP> DISMOUNT;
-- DROP DISKGROUP <DISKGROUP> INCLUDING CONTENTS;
