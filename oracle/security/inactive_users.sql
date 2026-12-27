/*
 * inactive_users.sql
 *
 * Purpose : Lists open database accounts that have not logged in for N days or never logged in, as candidates for locking.
 * Tested  : Oracle 19c
 * Changes : None. Read-only.
 * Usage   : sqlplus / as sysdba @inactive_users.sql   (edit the DEFINE line first)
 *
 * Author  : Mohamed Abouhashem
 *
 * Note    : DBA_USERS.LAST_LOGIN exists from Oracle 12.2 onwards.
 *           It records password-authenticated logins only; accounts that
 *           connect through proxy users or OS/Kerberos authentication
 *           may show no login. Review each account before taking action.
 */

DEFINE v_days = 90

SET LINESIZE 200 PAGESIZE 100 VERIFY OFF
COL username        FOR A30
COL account_status  FOR A20
COL profile         FOR A20

PROMPT == 1. Open accounts with no login in the last &v_days days
SELECT username, last_login, account_status, profile, created
FROM   dba_users
WHERE  oracle_maintained = 'N'      -- replaces the old default_tablespace filter
AND    account_status    = 'OPEN'
AND    last_login        < SYSTIMESTAMP - &v_days
ORDER  BY last_login;

PROMPT
PROMPT == 2. Open accounts that never logged in
SELECT username, account_status, profile, created
FROM   dba_users
WHERE  oracle_maintained = 'N'
AND    account_status    = 'OPEN'
AND    last_login IS NULL
ORDER  BY created;

PROMPT
PROMPT == 3. Candidate lock statements (review, then run by hand)
-- Nothing is executed here. Copy only the accounts you have confirmed.
SELECT '-- ALTER USER "' || username || '" ACCOUNT LOCK;' AS lock_statement
FROM   dba_users
WHERE  oracle_maintained = 'N'
AND    account_status    = 'OPEN'
AND    last_login        < SYSTIMESTAMP - &v_days
ORDER  BY username;
