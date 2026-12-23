/*
 * patch_level_check.sql
 *
 * Purpose : Verifies the patch level of the CDB and every PDB: datapatch history, invalid components and pending plug-in violations.
 * Tested  : Oracle 19c multitenant
 * Changes : None. Read-only.
 * Usage   : sqlplus / as sysdba @patch_level_check.sql
 *           Run from CDB$ROOT with all PDBs open; closed PDBs do not appear
 *           in the CDB_ views.
 *
 * What to look for
 *   The same latest patch with STATUS = SUCCESS in every container, no
 *   component in INVALID state, and no PENDING plug-in violation. A binary
 *   patched home with no matching row here means datapatch was not run.
 *
 * Author  : Mohamed Abouhashem
 */

SET LINESIZE 220
SET PAGESIZE 200
COLUMN version_full   FORMAT a17
COLUMN pdb_name       FORMAT a20
COLUMN name           FORMAT a20
COLUMN open_mode      FORMAT a12
COLUMN source_version FORMAT a30
COLUMN target_version FORMAT a30
COLUMN description    FORMAT a60
COLUMN comp_name      FORMAT a40
COLUMN cause          FORMAT a20
COLUMN message        FORMAT a70 WORD_WRAPPED
COLUMN action         FORMAT a40 WORD_WRAPPED

PROMPT
PROMPT === 1. Instances and PDBs ===
SELECT inst_id, instance_name, version_full, status FROM gv$instance ORDER BY inst_id;
SELECT con_id, name, open_mode, restricted FROM v$pdbs ORDER BY con_id;

PROMPT
PROMPT === 2. SQL patch history per container ===
SELECT NVL(p.name, 'CDB$ROOT') AS pdb_name,
       r.patch_id,
       r.action,
       r.status,
       TO_CHAR(r.action_time, 'YYYY-MM-DD HH24:MI') AS action_time,
       r.source_version,
       r.target_version,
       r.description
FROM   cdb_registry_sqlpatch r
LEFT   JOIN v$pdbs p ON p.con_id = r.con_id
ORDER  BY r.con_id, r.action_time;

PROMPT
PROMPT === 3. Components that are not VALID ===
SELECT con_id, comp_id, comp_name, version_full, status
FROM   cdb_registry
WHERE  status NOT IN ('VALID', 'OPTION OFF')
ORDER  BY con_id, comp_id;

PROMPT
PROMPT === 4. Unresolved plug-in violations ===
SELECT name, type, cause, message, action
FROM   pdb_plug_in_violations
WHERE  status <> 'RESOLVED'
ORDER  BY name, type, time;

/*
 * If section 2 is behind the patched binaries, or a violation reports a SQL
 * patch mismatch, open the PDBs and run datapatch as the Oracle home owner:
 *
 *   $ORACLE_HOME/OPatch/opatch lspatches
 *   $ORACLE_HOME/OPatch/datapatch -verbose
 */
