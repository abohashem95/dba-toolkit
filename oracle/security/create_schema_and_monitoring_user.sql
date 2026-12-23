/*
 * create_schema_and_monitoring_user.sql
 *
 * Purpose : Creates an application schema (own tablespace, quota, minimal privileges) and a separate read-only monitoring user.
 * Tested  : Oracle 19c (run inside the target PDB)
 * Changes : Creates a tablespace and two users and grants privileges. Review the substitution values first.
 * Usage   : sqlplus / as sysdba @create_schema_and_monitoring_user.sql
 *           Passwords are prompted with input hidden; nothing is stored in the script.
 *
 * Author  : Mohamed Abouhashem
 */

SET VERIFY OFF
ACCEPT app_user   PROMPT 'Application schema name: '
ACCEPT app_ts     PROMPT 'Tablespace name for it: '
ACCEPT app_pwd    PROMPT 'Application schema password: ' HIDE
ACCEPT mon_user   PROMPT 'Monitoring user name: '
ACCEPT mon_pwd    PROMPT 'Monitoring user password: ' HIDE

-- With OMF (db_create_file_dest set) no file name is needed. Otherwise add
-- DATAFILE '<DATA_DIR>/<file>.dbf' SIZE 1G.
-- AUTOEXTEND with a MAXSIZE stops one schema from filling the disk.
CREATE TABLESPACE &app_ts
  DATAFILE SIZE 1G AUTOEXTEND ON NEXT 256M MAXSIZE 20G;

-- Built with dynamic SQL so the password is quoted safely (a password that
-- contains special characters would otherwise break the statement).
BEGIN
  EXECUTE IMMEDIATE 'CREATE USER &app_user IDENTIFIED BY "' || '&app_pwd' || '"'
    || ' DEFAULT TABLESPACE &app_ts TEMPORARY TABLESPACE TEMP'
    || ' QUOTA UNLIMITED ON &app_ts';
END;
/

-- Grant explicit privileges instead of the legacy CONNECT / RESOURCE roles,
-- which carry more rights than an application schema normally needs.
GRANT CREATE SESSION, CREATE TABLE, CREATE VIEW, CREATE SEQUENCE,
      CREATE PROCEDURE, CREATE TRIGGER TO &app_user;

-- Read-only monitoring account for health-check scripts.
-- SELECT_CATALOG_ROLE reads the dictionary views without the very broad
-- SELECT ANY DICTIONARY, and keeps the account out of SYSTEM.
BEGIN
  EXECUTE IMMEDIATE 'CREATE USER &mon_user IDENTIFIED BY "' || '&mon_pwd' || '"'
    || ' DEFAULT TABLESPACE USERS TEMPORARY TABLESPACE TEMP';
END;
/
GRANT CREATE SESSION, SELECT_CATALOG_ROLE TO &mon_user;

-- Optional: a directory object for Data Pump / external tables. Granting on
-- it to a specific user is safer than granting WITH GRANT OPTION to SYSTEM.
-- CREATE OR REPLACE DIRECTORY <DIR_NAME> AS '<OS_PATH>';
-- GRANT READ, WRITE ON DIRECTORY <DIR_NAME> TO <USER_NAME>;

SELECT username, default_tablespace, account_status
FROM   dba_users
WHERE  username IN (UPPER('&app_user'), UPPER('&mon_user'));
