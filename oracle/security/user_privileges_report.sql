/*
 * user_privileges_report.sql
 *
 * Purpose : Lists everything one database user can do: roles (including nested ones), system and object privileges, quotas and admin rights.
 * Tested  : 19c
 * Changes : None. Read-only.
 * Usage   : sqlplus <ADMIN_USER>@<TNS_ALIAS> @user_privileges_report.sql   (prompts for the user name)
 *
 * Grants made to PUBLIC apply to every user and are not repeated here.
 *
 * Author  : Mohamed Abouhashem
 */

SET LINESIZE 200 PAGESIZE 200 VERIFY OFF

ACCEPT uname CHAR PROMPT 'User name: '

COLUMN username       FORMAT A30
COLUMN account_status FORMAT A20
COLUMN profile        FORMAT A24
COLUMN role_path      FORMAT A80
COLUMN privilege      FORMAT A40
COLUMN granted_via    FORMAT A30
COLUMN owner          FORMAT A30
COLUMN table_name     FORMAT A30

PROMPT === Account
SELECT username, account_status, profile, created
FROM   dba_users
WHERE  username = UPPER('&uname');

PROMPT === Roles, direct and nested
WITH granted (role_name, role_path) AS (
    SELECT granted_role, CAST(granted_role AS VARCHAR2(4000))
    FROM   dba_role_privs
    WHERE  grantee = UPPER('&uname')
    UNION ALL
    SELECT r.granted_role, g.role_path || ' > ' || r.granted_role
    FROM   dba_role_privs r
           JOIN granted g ON r.grantee = g.role_name
)
SELECT role_path
FROM   granted
ORDER  BY role_path;

PROMPT === System privileges
WITH granted (role_name) AS (
    SELECT granted_role
    FROM   dba_role_privs
    WHERE  grantee = UPPER('&uname')
    UNION ALL
    SELECT r.granted_role
    FROM   dba_role_privs r
           JOIN granted g ON r.grantee = g.role_name
),
grantees AS (
    SELECT UPPER('&uname') AS grantee FROM dual
    UNION
    SELECT role_name FROM granted
)
SELECT p.privilege, p.grantee AS granted_via, p.admin_option
FROM   dba_sys_privs p
       JOIN grantees g ON g.grantee = p.grantee
ORDER  BY p.privilege, p.grantee;

PROMPT === Object privileges
WITH granted (role_name) AS (
    SELECT granted_role
    FROM   dba_role_privs
    WHERE  grantee = UPPER('&uname')
    UNION ALL
    SELECT r.granted_role
    FROM   dba_role_privs r
           JOIN granted g ON r.grantee = g.role_name
),
grantees AS (
    SELECT UPPER('&uname') AS grantee FROM dual
    UNION
    SELECT role_name FROM granted
)
-- Large Oracle roles add thousands of grants on SYS objects, so only
-- non Oracle-maintained owners are listed for grants that come through a role.
SELECT p.owner, p.table_name, p.privilege, p.grantee AS granted_via, p.grantable
FROM   dba_tab_privs p
       JOIN grantees g ON g.grantee = p.grantee
       JOIN dba_users o ON o.username = p.owner
WHERE  p.grantee = UPPER('&uname')
OR     o.oracle_maintained = 'N'
ORDER  BY p.owner, p.table_name, p.privilege;

PROMPT === Tablespace quotas (MAX_MB of -1 means unlimited)
SELECT tablespace_name,
       ROUND(bytes / POWER(1024, 2)) AS used_mb,
       CASE max_bytes
         WHEN -1 THEN -1
         ELSE ROUND(max_bytes / POWER(1024, 2))
       END                           AS max_mb
FROM   dba_ts_quotas
WHERE  username = UPPER('&uname')
ORDER  BY tablespace_name;

PROMPT === Administrative privileges from the password file
SELECT username, sysdba, sysoper, sysbackup, sysdg, syskm, sysasm
FROM   v$pwfile_users
WHERE  username = UPPER('&uname');

UNDEFINE uname
