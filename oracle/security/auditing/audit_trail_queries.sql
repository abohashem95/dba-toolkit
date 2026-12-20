/*
 * audit_trail_queries.sql
 *
 * Purpose : Reads the traditional Oracle audit trail: failed logins, recent sessions, DML by object or action, and configured audit options.
 * Tested  : 19c, mixed mode with a traditional audit trail (not purely unified auditing; run on a test system first)
 * Changes : None. Read-only.
 * Usage   : sqlplus / as sysdba @audit_trail_queries.sql   (edit the DEFINE lines first)
 *
 * Author  : Mohamed Abouhashem
 */
SET LINESIZE 220 PAGESIZE 100 VERIFY OFF
COL username    FOR A20
COL os_username FOR A15
COL userhost    FOR A25
COL obj_name    FOR A30
COL action_name FOR A20

DEFINE audit_user   = '<DB_USER>'
DEFINE audit_object = '<OBJECT_NAME>'
DEFINE hours_back   = 24

-- Note: traditional auditing is deprecated since 12c in favour of unified
-- auditing. If the database runs in pure unified mode, query UNIFIED_AUDIT_TRAIL
-- instead; DBA_AUDIT_TRAIL will be empty.

PROMPT == Audit options configured (statement level)
SELECT user_name, audit_option, success, failure FROM dba_stmt_audit_opts ORDER BY user_name, audit_option;

PROMPT == Audit options configured (privilege level)
SELECT user_name, privilege, success, failure FROM dba_priv_audit_opts ORDER BY user_name, privilege;

PROMPT == Failed logins in the last &hours_back hours
SELECT username, os_username, userhost,
       TO_CHAR(timestamp, 'YYYY-MM-DD HH24:MI:SS') AS event_time,
       returncode
  FROM dba_audit_session
 WHERE returncode <> 0
   AND timestamp > SYSDATE - &hours_back / 24
 ORDER BY timestamp DESC;

PROMPT == Activity of one user in the last &hours_back hours
SELECT username, userhost, os_username, action_name, owner, obj_name,
       TO_CHAR(timestamp, 'YYYY-MM-DD HH24:MI:SS') AS event_time
  FROM dba_audit_trail
 WHERE username = UPPER('&audit_user')
   AND timestamp > SYSDATE - &hours_back / 24
 ORDER BY timestamp DESC;

PROMPT == Who ran DELETE statements (last &hours_back hours)
SELECT username, os_username, action_name, obj_name,
       TO_CHAR(timestamp, 'YYYY-MM-DD HH24:MI:SS') AS event_time
  FROM dba_audit_trail
 WHERE action_name = 'DELETE'
   AND timestamp > SYSDATE - &hours_back / 24
 ORDER BY timestamp DESC;

PROMPT == All audited activity on one object
SELECT username, os_username, action_name, obj_name,
       TO_CHAR(timestamp, 'YYYY-MM-DD HH24:MI:SS') AS event_time
  FROM dba_audit_trail
 WHERE obj_name = UPPER('&audit_object')
 ORDER BY timestamp;
