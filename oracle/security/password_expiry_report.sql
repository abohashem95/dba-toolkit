/*
 * password_expiry_report.sql
 *
 * Purpose : Shows effective password limits per profile and the accounts that are expired, locked or about to expire.
 * Tested  : 19c
 * Changes : None as shipped (read-only report). The commented statements create a profile and change accounts.
 * Usage   : sqlplus <USER>@<TNS_ALIAS> @password_expiry_report.sql   (connect to the PDB you want to check)
 *
 * Author  : Mohamed Abouhashem
 */

SET LINESIZE 200 PAGESIZE 100 VERIFY OFF
DEFINE warn_days = 14

COLUMN profile         FORMAT A30
COLUMN resource_name   FORMAT A30
COLUMN effective_limit FORMAT A40
COLUMN username        FORMAT A30
COLUMN account_status  FORMAT A32

PROMPT === Effective password limits (a limit of DEFAULT is resolved)
SELECT p.profile,
       p.resource_name,
       CASE p.limit
         WHEN 'DEFAULT' THEN d.limit || ' (from DEFAULT)'
         ELSE p.limit
       END AS effective_limit
FROM   dba_profiles p
       JOIN dba_profiles d
         ON  d.profile       = 'DEFAULT'
         AND d.resource_name = p.resource_name
WHERE  p.resource_type = 'PASSWORD'
ORDER  BY p.profile, p.resource_name;

PROMPT === Non Oracle-maintained accounts that need attention
SELECT username,
       profile,
       account_status,
       lock_date,
       expiry_date
FROM   dba_users
WHERE  oracle_maintained = 'N'
AND    (account_status <> 'OPEN' OR expiry_date < SYSDATE + &warn_days)
ORDER  BY expiry_date NULLS LAST, username;

/*
 * Service accounts that must not expire
 * Do not set PASSWORD_LIFE_TIME to UNLIMITED on the DEFAULT profile: that
 * silently removes expiry for every user on it, people included. Give the
 * service accounts their own profile, keep lockout protection on it, and
 * rotate their passwords as a planned change.
 *
 * CREATE PROFILE <SERVICE_PROFILE> LIMIT
 *   PASSWORD_LIFE_TIME    UNLIMITED
 *   FAILED_LOGIN_ATTEMPTS 10
 *   PASSWORD_LOCK_TIME    1/24;
 *
 * ALTER USER <USER_NAME> PROFILE <SERVICE_PROFILE>;
 *
 * An account already in EXPIRED or EXPIRED(GRACE) status is not fixed by the
 * profile change alone; its password has to be set again. In SQL*Plus this
 * prompts for it, so it never appears in a script or history:
 *
 * PASSWORD <USER_NAME>
 *
 * Unlock a locked account only after finding out why it was locked
 * (a wrong password in an application keeps locking it again):
 *
 * ALTER USER <USER_NAME> ACCOUNT UNLOCK;
 */
