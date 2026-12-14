/*
 * create_application_user.sql
 *
 * Purpose : Create least-privilege MySQL / MariaDB application accounts (runtime and schema owner), with optional ProxySQL registration.
 * Tested  : MySQL 8.0
 * Changes : Creates two users and grants them privileges on one database. Run as an administrative user.
 * Usage   : Replace <DB_NAME>, <APP_USER>, <OWNER_USER>, <APP_HOST> and the password placeholders,
 *           then run the sections you need. Use a long random password for each account.
 *
 * Author  : Mohamed Abouhashem
 */

-- Two accounts on purpose:
--   <APP_USER>   what the application connects with. Reads and writes rows, cannot change the schema.
--   <OWNER_USER> used only by deployments and migrations.
--
-- <APP_HOST> is the address the SERVER sees. Behind ProxySQL that is the proxy's address, not the
-- application's. Create one account per host or use a narrow pattern; avoid '%'.
--
-- In a database-level GRANT, "_" and "%" in the database name are wildcards. Escape them
-- (for example `sales\_db`), or the grant also covers look-alike database names.

-- ---------------------------------------------------------------------------
-- 1. Accounts
-- ---------------------------------------------------------------------------
CREATE USER IF NOT EXISTS '<APP_USER>'@'<APP_HOST>'   IDENTIFIED BY '<APP_PASSWORD>';
CREATE USER IF NOT EXISTS '<OWNER_USER>'@'<APP_HOST>' IDENTIFIED BY '<OWNER_PASSWORD>';

-- ---------------------------------------------------------------------------
-- 2. Privileges
-- ---------------------------------------------------------------------------
GRANT SELECT, INSERT, UPDATE, DELETE, EXECUTE, SHOW VIEW, CREATE TEMPORARY TABLES
   ON `<DB_NAME>`.* TO '<APP_USER>'@'<APP_HOST>';

GRANT SELECT, INSERT, UPDATE, DELETE, EXECUTE, SHOW VIEW, CREATE TEMPORARY TABLES,
      CREATE, ALTER, DROP, INDEX, REFERENCES, CREATE VIEW, CREATE ROUTINE, ALTER ROUTINE,
      TRIGGER, EVENT, LOCK TABLES
   ON `<DB_NAME>`.* TO '<OWNER_USER>'@'<APP_HOST>';

-- Narrower still: grant on single objects when the application needs only a few tables.
-- GRANT SELECT, INSERT ON `<DB_NAME>`.`<TABLE_NAME>` TO '<APP_USER>'@'<APP_HOST>';

-- ---------------------------------------------------------------------------
-- 3. Verify
-- ---------------------------------------------------------------------------
SHOW GRANTS FOR '<APP_USER>'@'<APP_HOST>';
SHOW GRANTS FOR '<OWNER_USER>'@'<APP_HOST>';

-- Accounts that can still connect from anywhere (review each one):
SELECT user, host FROM mysql.user WHERE host = '%' ORDER BY user;

-- ---------------------------------------------------------------------------
-- 4. Optional: register the runtime account in ProxySQL
--    Run on the ProxySQL admin interface (port 6032), NOT on the database server.
--    Check that your ProxySQL version supports the account's authentication plugin
--    (MySQL 8.0 defaults to caching_sha2_password).
-- ---------------------------------------------------------------------------
-- INSERT INTO mysql_users (username, password, default_schema, default_hostgroup)
-- VALUES ('<APP_USER>', '<APP_PASSWORD>', '<DB_NAME>', <WRITER_HOSTGROUP>);
-- LOAD MYSQL USERS TO RUNTIME;
-- SAVE MYSQL USERS TO DISK;
--
-- Then test through the proxy (the client prompts for the password):
--   mysql -u <APP_USER> -p -h 127.0.0.1 -P 6033 <DB_NAME>
