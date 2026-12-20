/*
 * asm_rebalance_status.sql
 *
 * Purpose : Shows running ASM rebalance operations with progress and estimated minutes left, across all instances.
 * Tested  : 19c (written from standard GV$ASM views, run on a test system first)
 * Changes : None. Read-only.
 * Usage   : Connect to the ASM instance: sqlplus / as sysasm @asm_rebalance_status.sql
 *
 * Author  : Mohamed Abouhashem
 */
SET LINESIZE 200 PAGESIZE 100
COL name FOR A15

SELECT dg.name,
       op.inst_id,
       op.group_number,
       op.operation,
       op.pass,
       op.state,
       op.power,
       op.sofar,
       op.est_work,
       op.est_rate,
       op.est_minutes,
       op.error_code
  FROM gv$asm_operation op
  JOIN gv$asm_diskgroup dg
    ON dg.inst_id      = op.inst_id
   AND dg.group_number = op.group_number;

-- No rows means no rebalance is running.
