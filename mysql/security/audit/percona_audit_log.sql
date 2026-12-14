/*
 * percona_audit_log.sql
 *
 * Purpose : Enable the Percona Server audit log plugin with JSON output and size-based rotation.
 * Tested  : Percona Server for MySQL 8.0
 * Changes : Installs a plugin and needs a config file edit plus a restart. Logging adds I/O.
 * Usage   : 1) Install the plugin (section 1).  2) Put the settings from section 2 in the
 *           [mysqld] section of the server config file.  3) Restart mysqld.  4) Verify (section 3).
 *           This plugin ships with Percona Server only; MySQL Community does not include it.
 *
 * Author  : Mohamed Abouhashem
 */

-- 1. Install the plugin (once per server)
INSTALL PLUGIN audit_log SONAME 'audit_log.so';

-- 2. Settings for the [mysqld] section of the config file (shown as comments):
--
--    audit_log_format            = JSON
--    audit_log_file              = <AUDIT_DIR>/audit.log
--    audit_log_rotate_on_size    = 104857600     # 100 MB per file
--    audit_log_rotations         = 50            # keep 50 old files
--    audit_log_policy            = COMMANDS      # log only the commands listed below
--    audit_log_include_commands  = 'connect,quit,create_user,alter_user,drop_user,grant,revoke,set_password,create_db,drop_db,alter_db,create_table,alter_table,drop_table,truncate,kill,shutdown'
--
--    audit_log_policy = ALL logs every statement and ignores the include/exclude command lists.
--    Use COMMANDS to keep the file small. To send events to syslog instead of a file, set
--    audit_log_handler = SYSLOG and audit_log_syslog_ident = <IDENT>.

-- 3. Verify after the restart
SHOW GLOBAL VARIABLES LIKE 'audit_log%';
SELECT plugin_name, plugin_status FROM information_schema.plugins WHERE plugin_name = 'audit_log';

-- 4. Names accepted by audit_log_include_commands come from the statement instruments:
SELECT SUBSTRING_INDEX(name, '/', -1) AS command_name
FROM performance_schema.setup_instruments
WHERE name LIKE 'statement/sql/%'
ORDER BY command_name;
