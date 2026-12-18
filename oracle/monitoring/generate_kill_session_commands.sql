/*
 * generate_kill_session_commands.sql
 *
 * Purpose : Generate ALTER SYSTEM KILL SESSION statements for all sessions of one database user on every RAC instance, for review before running.
 * Tested  : Oracle 19c (RAC and single instance)
 * Changes : None. Read-only; it only prints statements, it never executes them.
 * Usage   : sqlplus / as sysdba @generate_kill_session_commands.sql <USERNAME>
 *           Review the output, then run the lines you really want.
 *
 * Author  : Mohamed Abouhashem
 */

SET LINES 240 PAGES 0 FEEDBACK OFF VERIFY OFF
COLUMN cmd FORMAT a200

-- WARNING: killing sessions rolls back their open transactions. Check STATUS,
-- SQL_ID and LAST_CALL_ET first, and never target SYS or background sessions.

-- What would be killed (review this list first)
PROMPT === Sessions of &1 ===
SELECT inst_id, sid, serial#, status, machine, program,
       ROUND(last_call_et/60) AS idle_min
FROM   gv$session
WHERE  username = UPPER('&1')
AND    type = 'USER'
ORDER  BY inst_id, last_call_et DESC;

-- Generated statements. "@inst_id" lets you run them from any RAC node.
PROMPT === Generated commands (not executed) ===
SELECT 'ALTER SYSTEM KILL SESSION ''' || sid || ',' || serial# || ',@' || inst_id || ''' IMMEDIATE;' AS cmd
FROM   gv$session
WHERE  username = UPPER('&1')
AND    type = 'USER'
AND    sid <> SYS_CONTEXT('USERENV', 'SID')
ORDER  BY inst_id, sid;

-- Tip: after a KILL, sessions may stay in KILLED status while rollback finishes.
-- If the OS process must be removed, use the SPID from gv$process (join on paddr = addr).