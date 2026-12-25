/*
 * drop_rac_database.sql
 *
 * Purpose : Runbook to drop a RAC database, including the fix for ORA-01586 (database must be mounted EXCLUSIVE).
 * Tested  : Oracle 19c RAC with ASM
 * Changes : DESTRUCTIVE. Drops the database and its files. Every destructive step is commented out.
 * Usage   : Read it, then run step by step as SYSDBA on ONE node. Confirm the database name first.
 *
 * Author  : Mohamed Abouhashem
 */

-- WARNING: this permanently removes the database. Take a backup you have
-- tested if there is any chance the data is still needed.

-- Step 0: confirm you are on the right database and instance.
SELECT name, db_unique_name, open_mode, database_role FROM v$database;
SELECT instance_name, host_name, status FROM gv$instance;

-- Step 1 (shell): stop the other instances so only one node remains.
--   srvctl stop database -db <DB_UNIQUE_NAME> -o immediate
--   srvctl stop instance -db <DB_UNIQUE_NAME> -instance <INSTANCE_ON_OTHER_NODE>

-- Step 2: bring the remaining instance to MOUNT in restricted mode.
-- SHUTDOWN IMMEDIATE;
-- STARTUP RESTRICT MOUNT;

-- Step 3: DROP DATABASE needs an exclusive mount. On a RAC database it fails with:
--   ORA-01586: database must be mounted EXCLUSIVE and not open for this operation
-- Fix: turn the cluster flag off for this start only, then restart exclusive.
-- ALTER SYSTEM SET cluster_database = FALSE SID='*' SCOPE=SPFILE;
-- SHUTDOWN IMMEDIATE;
-- STARTUP MOUNT EXCLUSIVE RESTRICT;

-- Step 4: drop it. This deletes datafiles, control files and online redo logs.
-- DROP DATABASE;

-- Step 5 (shell): remove the clusterware registration.
--   srvctl remove database -db <DB_UNIQUE_NAME>

-- Step 6 (shell, asmcmd): check what is left in the disk groups and remove
-- only leftovers of THIS database. Look before you delete.
--   asmcmd ls +<DATA_DG>/<DB_UNIQUE_NAME>
--   asmcmd ls +<FRA_DG>/<DB_UNIQUE_NAME>
--   asmcmd rm -rf +<DATA_DG>/<DB_UNIQUE_NAME>
--   asmcmd rm -rf +<FRA_DG>/<DB_UNIQUE_NAME>

-- Step 7: tidy up the oratab entry, password file, listener/TNS aliases,
-- and the audit/diag directories for the dropped instances on every node.
