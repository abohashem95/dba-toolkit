/*
 * mariadb_server_audit.sql
 *
 * Purpose : Enable the MariaDB Audit Plugin (server_audit) to log connections, DDL and DML to a rotating file.
 * Tested  : MariaDB 10.6
 * Changes : Installs a plugin and sets global audit variables. Logging adds I/O; test the load first.
 * Usage   : Run as a privileged user. To keep the settings after a restart, put the same
 *           variables in the [mariadb] section of the server config file as well.
 *
 * Author  : Mohamed Abouhashem
 */

-- 1. Install the plugin (once per server). It is loaded from the plugin directory.
INSTALL SONAME 'server_audit';

-- 2. Where and how much to write. Use a directory the mysql OS user can write to,
--    on a disk with room: audit files grow fast on busy servers.
SET GLOBAL server_audit_output_type     = 'FILE';
SET GLOBAL server_audit_file_path       = '<AUDIT_DIR>/server_audit.log';
SET GLOBAL server_audit_file_rotate_size = 104857600;   -- 100 MB per file
SET GLOBAL server_audit_file_rotations  = 50;           -- keep 50 old files

-- 3. What to record. CONNECT = logins, logouts and failed logins.
--    QUERY_DDL = CREATE/ALTER/DROP/TRUNCATE, QUERY_DCL = users and grants,
--    QUERY_DML = INSERT/UPDATE/DELETE/SELECT (QUERY_DML_NO_SELECT skips SELECT to reduce volume).
SET GLOBAL server_audit_events = 'CONNECT,QUERY_DDL,QUERY_DCL';

-- 4. Do not log noisy service accounts such as monitoring or backup users.
SET GLOBAL server_audit_excl_users = '<MONITOR_USER>,<BACKUP_USER>';

-- 5. Turn logging on and verify.
SET GLOBAL server_audit_logging = ON;
SHOW GLOBAL VARIABLES LIKE 'server_audit%';
SELECT plugin_name, plugin_status FROM information_schema.plugins WHERE plugin_name = 'SERVER_AUDIT';

-- 6. To stop logging without uninstalling:
-- SET GLOBAL server_audit_logging = OFF;
