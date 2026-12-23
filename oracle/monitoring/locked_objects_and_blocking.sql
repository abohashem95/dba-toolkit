/*
 * locked_objects_and_blocking.sql
 *
 * Purpose : Shows who is blocking whom across all instances, which objects are locked by open transactions, and by which sessions.
 * Tested  : Oracle 19c, single instance and RAC
 * Changes : None. Read-only.
 * Usage   : sqlplus / as sysdba @locked_objects_and_blocking.sql
 *
 * What to look for
 *   Start with section 1: the final blocker is the session to investigate,
 *   not the sessions queued behind it. An INACTIVE final blocker with an old
 *   transaction is usually an application that forgot to commit.
 *
 * Author  : Mohamed Abouhashem
 */

SET LINESIZE 220
SET PAGESIZE 200
COLUMN username    FORMAT a18
COLUMN osuser      FORMAT a15
COLUMN machine     FORMAT a25
COLUMN program     FORMAT a28
COLUMN event       FORMAT a38
COLUMN owner       FORMAT a18
COLUMN object_name FORMAT a30
COLUMN lock_mode   FORMAT a18

PROMPT
PROMPT === 1. Blocked sessions and their final blocker ===
SELECT w.inst_id,
       w.sid,
       w.serial#,
       w.username,
       w.sql_id,
       w.event,
       w.seconds_in_wait,
       w.blocking_instance       AS blk_inst,
       w.blocking_session        AS blk_sid,
       w.final_blocking_instance AS final_inst,
       w.final_blocking_session  AS final_sid
FROM   gv$session w
WHERE  w.blocking_session IS NOT NULL
ORDER  BY w.final_blocking_instance, w.final_blocking_session, w.seconds_in_wait DESC;

PROMPT
PROMPT === 2. Final blockers: who they are ===
SELECT b.inst_id,
       b.sid,
       b.serial#,
       b.username,
       b.status,
       b.osuser,
       b.machine,
       b.program,
       b.sql_id,
       b.prev_sql_id,
       ROUND(b.last_call_et / 60, 1) AS mins_in_status
FROM   gv$session b
WHERE  (b.inst_id, b.sid) IN (SELECT final_blocking_instance, final_blocking_session
                              FROM   gv$session
                              WHERE  final_blocking_session IS NOT NULL)
ORDER  BY b.inst_id, b.sid;

PROMPT
PROMPT === 3. Objects locked by open transactions ===
-- LOCKED_MODE 3 (row exclusive) is normal for DML; it blocks others only when
-- they need the same rows or an incompatible table lock (for example DDL).
SELECT s.inst_id,
       s.sid,
       s.serial#,
       s.username,
       s.status,
       s.osuser,
       s.machine,
       o.owner,
       o.object_name,
       o.object_type,
       DECODE(l.locked_mode,
              0, 'NONE',
              1, 'NULL',
              2, 'ROW SHARE',
              3, 'ROW EXCLUSIVE',
              4, 'SHARE',
              5, 'SHARE ROW EXCL',
              6, 'EXCLUSIVE') AS lock_mode
FROM   gv$locked_object l
JOIN   gv$session s
       ON  s.inst_id = l.inst_id
       AND s.sid     = l.session_id
JOIN   dba_objects o
       ON  o.object_id = l.object_id
ORDER  BY o.owner, o.object_name, s.inst_id, s.sid;

/*
 * Killing a blocker rolls back its whole transaction. Confirm with the owner
 * first, then run it yourself (values come from section 2):
 *
 *   ALTER SYSTEM KILL SESSION '<SID>,<SERIAL#>,@<INST_ID>' IMMEDIATE;
 */
