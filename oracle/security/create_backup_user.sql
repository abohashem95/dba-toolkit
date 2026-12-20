/*
 * create_backup_user.sql
 *
 * Purpose : Create a dedicated least-privilege backup user that connects with the SYSBACKUP privilege for RMAN.
 * Tested  : 19c
 * Changes : Creates a user and grants SYSBACKUP. Password is prompted, never stored in the script.
 * Usage   : sqlplus / as sysdba @create_backup_user.sql   (then connect with: rman target "<BACKUP_USER>@<TNS_ALIAS> as sysbackup")
 *
 * Author  : Mohamed Abouhashem
 */

-- The account is created without a password; the SQL*Plus PASSWORD command then
-- asks for it twice with hidden input, so it never appears in the script, in a
-- substitution variable or in the echoed statement.
SET VERIFY OFF
ACCEPT backup_user  CHAR DEFAULT 'BACKUP_USER' PROMPT 'Backup user name [BACKUP_USER]: '

-- In a multitenant database run this in CDB$ROOT and create a common user (C##<NAME>)
-- if the backup must cover all PDBs.
CREATE USER &backup_user NO AUTHENTICATION
  DEFAULT TABLESPACE users
  TEMPORARY TABLESPACE temp
  PROFILE default
  ACCOUNT UNLOCK;

-- Set the password before granting SYSBACKUP.
PASSWORD &backup_user

-- SYSBACKUP is enough for RMAN backup/restore; avoid using SYSDBA for routine backups.
-- CONNECT is only needed if the user must open ordinary sessions.
GRANT CREATE SESSION TO &backup_user;
GRANT SYSBACKUP TO &backup_user;

-- Verify
SELECT username, sysdba, sysoper, sysbackup FROM v$pwfile_users WHERE username = UPPER('&backup_user');