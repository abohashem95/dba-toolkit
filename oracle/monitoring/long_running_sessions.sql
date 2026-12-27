/*
 * long_running_sessions.sql
 *
 * Purpose : Lists user sessions that have been active too long, with a WARNING/CRITICAL level and long-operation progress.
 * Tested  : 19c
 * Changes : None. Read-only.
 * Usage   : sqlplus / as sysdba @long_running_sessions.sql
 *           Adjust WARN_MIN and CRIT_MIN below. Works on single instance and RAC (GV$).
 *
 * Author  : Mohamed Abouhashem
 */

DEFINE warn_min = 60
DEFINE crit_min = 120

SET LINESIZE 220 PAGESIZE 100 VERIFY OFF
COLUMN severity     FORMAT A8
COLUMN session_id   FORMAT A18
COLUMN username     FORMAT A20
COLUMN osuser       FORMAT A15
COLUMN machine      FORMAT A25  TRUNCATE
COLUMN program      FORMAT A28  TRUNCATE
COLUMN wait_event   FORMAT A35  TRUNCATE
COLUMN sql_text     FORMAT A60  TRUNCATE
COLUMN opname       FORMAT A30  TRUNCATE
COLUMN target       FORMAT A35  TRUNCATE

PROMPT
PROMPT === Active user sessions running longer than &warn_min minutes ===

-- LAST_CALL_ET on an ACTIVE session is the time since the current call started,
-- so it catches long calls even when they never appear in V$SESSION_LONGOPS.
SELECT CASE WHEN s.last_call_et >= &crit_min * 60 THEN 'CRITICAL'
            ELSE 'WARNING'
       END                                        AS severity,
       s.sid || ',' || s.serial# || ',@' || s.inst_id AS session_id,
       s.username,
       s.osuser,
       s.machine,
       s.program,
       ROUND(s.last_call_et / 60)                 AS elapsed_min,
       s.sql_id,
       s.event                                    AS wait_event,
       s.blocking_session,
       q.sql_text
  FROM gv$session s
  LEFT JOIN gv$sql q
    ON  q.inst_id      = s.inst_id
    AND q.sql_id       = s.sql_id
    AND q.child_number = s.sql_child_number
 WHERE s.status       = 'ACTIVE'
   AND s.type        <> 'BACKGROUND'
   AND s.username     IS NOT NULL
   AND s.last_call_et >= &warn_min * 60
 ORDER BY s.last_call_et DESC;

PROMPT
PROMPT === Long operations still running (progress and estimated time left) ===

SELECT l.sid || ',' || l.serial# || ',@' || l.inst_id AS session_id,
       l.username,
       l.opname,
       l.target,
       ROUND(l.sofar / NULLIF(l.totalwork, 0) * 100, 1) AS pct_done,
       ROUND(l.elapsed_seconds / 60)                    AS elapsed_min,
       ROUND(l.time_remaining  / 60)                    AS remaining_min,
       l.sql_id
  FROM gv$session_longops l
  JOIN gv$session s
    ON  s.inst_id = l.inst_id
    AND s.sid     = l.sid
    AND s.serial# = l.serial#
 WHERE l.time_remaining > 0
   AND s.status = 'ACTIVE'
 ORDER BY l.time_remaining DESC;

/*
 * Enterprise Manager Metric Extension
 * -----------------------------------
 * To alert on this, use the query below (no substitution variables, one row,
 * one text column: the oldest offender). Alert when the value contains
 * WARNING or CRITICAL.
 *
 * SELECT CASE WHEN last_call_et >= 7200 THEN 'CRITICAL' ELSE 'WARNING' END
 *        || ' - SESSION(' || sid || ',' || serial# || ',@' || inst_id || ')'
 *        || ' USER(' || username || ') SQL_ID(' || sql_id || ') '
 *        || ROUND(last_call_et / 60) || ' MIN' AS details
 *   FROM gv$session
 *  WHERE status = 'ACTIVE'
 *    AND type <> 'BACKGROUND'
 *    AND username IS NOT NULL
 *    AND last_call_et >= 3600
 *  ORDER BY last_call_et DESC
 *  FETCH FIRST 1 ROW ONLY;
 */
