/*
 * pdb_and_rac_services.sql
 *
 * Purpose : Create, list, start and remove database services for a PDB and a RAC / Data Guard setup (srvctl and DBMS_SERVICE), plus the ORA-12516 listener check.
 * Tested  : Oracle 19c multitenant, RAC with physical standby
 * Changes : Read-only queries are active; every service or PDB change is commented out.
 * Usage   : Run the queries as SYSDBA from the CDB root. Copy the srvctl lines to a shell
 *           of the Oracle home owner. Replace the <PLACEHOLDERS>.
 *
 * Author  : Mohamed Abouhashem
 */

SET LINES 200 PAGES 200
COLUMN name FORMAT a40
COLUMN pdb FORMAT a20
COLUMN network_name FORMAT a30

-- 1. Services per PDB (CDB level)
SELECT con_id, pdb, name, network_name
FROM   cdb_services
WHERE  pdb IS NOT NULL AND con_id > 2
ORDER  BY pdb, name;

-- 2. All services of the current container, with creation date
SELECT name, pdb, network_name, creation_date
FROM   dba_services
ORDER  BY name;

/*
 * 3. RAC: services with srvctl (run from the shell, not SQL*Plus)
 *
 *    A role-based service starts only when the database has that role, so
 *    the same service name can exist on primary and standby:
 *
 *    srvctl add service -db <DB_UNIQUE_NAME> -service <SERVICE_NAME> \
 *           -pdb <PDB_NAME> -role PHYSICAL_STANDBY -preferred <INST1>,<INST2>
 *    srvctl start service -db <DB_UNIQUE_NAME> -service <SERVICE_NAME>
 *    srvctl status service -db <DB_UNIQUE_NAME>
 *    srvctl stop service -db <DB_UNIQUE_NAME> -service <SERVICE_NAME>
 *
 *    Change preferred instances of an existing service:
 *    srvctl modify service -db <DB_UNIQUE_NAME> -service <SERVICE_NAME> \
 *           -modifyconfig -preferred <INST1>,<INST2>
 *
 *    Repeat the "add" on the standby cluster with the standby DB_UNIQUE_NAME.
 *    Note: srvctl "-d" / "-s" short options still work, long options are clearer.
 */

/*
 * 4. Non-RAC / manual PDB service (uncomment to use)
 *
 * ALTER SESSION SET CONTAINER = <PDB_NAME>;
 * EXEC DBMS_SERVICE.CREATE_SERVICE('<SERVICE_NAME>', '<SERVICE_NAME>');
 * EXEC DBMS_SERVICE.START_SERVICE('<SERVICE_NAME>', DBMS_SERVICE.ALL_INSTANCES);
 *
 * -- Make the PDB open (and its services start) automatically after restart
 * ALTER PLUGGABLE DATABASE <PDB_NAME> OPEN INSTANCES=ALL;
 * ALTER PLUGGABLE DATABASE <PDB_NAME> SAVE STATE INSTANCES=ALL;
 *
 * -- Removal: stop first, then delete
 * EXEC DBMS_SERVICE.STOP_SERVICE('<SERVICE_NAME>', DBMS_SERVICE.ALL_INSTANCES);
 * EXEC DBMS_SERVICE.DELETE_SERVICE('<SERVICE_NAME>');
 */

/*
 * 5. ORA-12516 (listener found no available handler)
 *    Check that the service is registered and the instance is not at its
 *    PROCESSES limit before touching listener settings:
 */
SELECT resource_name, current_utilization, max_utilization, limit_value
FROM   v$resource_limit
WHERE  resource_name IN ('processes', 'sessions');

SHOW PARAMETER local_listener
SHOW PARAMETER listener_networks

-- Force immediate registration with the listener (harmless):
-- ALTER SYSTEM REGISTER;
--
-- Only if local_listener is wrong (RAC normally uses the SCAN/VIP setup, do not
-- hard-code an IP there):
-- ALTER SYSTEM SET local_listener='(ADDRESS=(PROTOCOL=TCP)(HOST=<HOST_OR_VIP>)(PORT=1521))' SCOPE=BOTH SID='<INSTANCE>';