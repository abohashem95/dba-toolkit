/*
 * rename_pdb.sql
 *
 * Purpose : Runbook to rename a pluggable database, with the checks to run before and after.
 * Tested  : 19c (run on a test system first)
 * Changes : Renames a PDB and needs an outage for it. Every change statement is commented out on purpose.
 * Usage   : Run as SYSDBA from CDB$ROOT. Replace <OLD_PDB> and <NEW_PDB>, then run one step at a time.
 *
 * Before you start
 *   - The default service is renamed with the PDB. Plan to update connect
 *     strings, tnsnames.ora, srvctl services and backup jobs that use the old name.
 *   - In Data Guard, check how the rename will behave on your standby first.
 *
 * Author  : Mohamed Abouhashem
 */

SET LINESIZE 160 PAGESIZE 100
COLUMN name     FORMAT A40
COLUMN con_name FORMAT A30

-- Step 1. Record the current state, services and saved state.
SELECT name, open_mode, restricted
FROM   v$pdbs
ORDER  BY name;

SELECT pdb, name
FROM   cdb_services
WHERE  pdb = UPPER('<OLD_PDB>')
ORDER  BY name;

SELECT con_name, instance_name, state
FROM   dba_pdb_saved_states;

-- Step 2. Close the PDB on every instance, then open it restricted on this one
-- only. WARNING: CLOSE IMMEDIATE disconnects all sessions of the PDB.
-- ALTER PLUGGABLE DATABASE <OLD_PDB> CLOSE IMMEDIATE INSTANCES=ALL;
-- ALTER PLUGGABLE DATABASE <OLD_PDB> OPEN RESTRICTED;

-- Step 3. Rename. This must be run from inside the PDB.
-- ALTER SESSION SET CONTAINER = <OLD_PDB>;
-- ALTER PLUGGABLE DATABASE <OLD_PDB> RENAME GLOBAL_NAME TO <NEW_PDB>;

-- Step 4. Restart it in normal mode and keep it open after an instance restart.
-- ALTER PLUGGABLE DATABASE CLOSE IMMEDIATE;
-- ALTER SESSION SET CONTAINER = CDB$ROOT;
-- ALTER PLUGGABLE DATABASE <NEW_PDB> OPEN INSTANCES=ALL;
-- ALTER PLUGGABLE DATABASE <NEW_PDB> SAVE STATE INSTANCES=ALL;

-- Step 5. Verify, then re-create any custom services under the new name.
SELECT name, open_mode, restricted
FROM   v$pdbs
ORDER  BY name;

SELECT pdb, name
FROM   cdb_services
WHERE  pdb = UPPER('<NEW_PDB>')
ORDER  BY name;
