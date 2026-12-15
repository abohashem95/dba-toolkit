/*
 * connections_by_user_host.sql
 *
 * Purpose : Count current connections per user and client host, with totals, and compare them with max_connections.
 * Tested  : MySQL 8.0, MariaDB 10.6
 * Changes : None. Read-only.
 * Usage   : mysql -u <DBA_USER> -p < connections_by_user_host.sql
 *           Needs the PROCESS privilege to see sessions of other users.
 *
 * Author  : Mohamed Abouhashem
 */

-- 1. Connections per user and client host, with a subtotal per user and a grand total (WITH ROLLUP).
--    The port is cut off the host column, so one client host is one row, not one row per source port.
--    Internal threads ("system user") and the event scheduler are left out; add your own
--    monitoring account to the NOT IN list if it should not be counted.
SELECT IFNULL(usr, 'All users') AS user_name,
       IFNULL(hst, 'All hosts') AS client_host,
       COUNT(*)                 AS connections,
       SUM(command <> 'Sleep')  AS active_now
FROM (
       SELECT user AS usr,
              IF(LOCATE(':', host) > 0, LEFT(host, LOCATE(':', host) - 1), host) AS hst,
              command
       FROM   information_schema.processlist
       WHERE  user NOT IN ('system user', 'event_scheduler')
     ) AS s
GROUP BY usr, hst WITH ROLLUP;

-- 2. How close are we to the limit?
--    Max_used_connections is the high-water mark since the last restart.
--    Connection_errors_max_connections > 0 means clients were refused at some point.
SELECT @@global.max_connections                                   AS max_connections,
       (SELECT COUNT(*) FROM information_schema.processlist)      AS current_connections,
       (SELECT VARIABLE_VALUE FROM performance_schema.global_status
         WHERE VARIABLE_NAME = 'Max_used_connections')            AS max_used_connections,
       (SELECT VARIABLE_VALUE FROM performance_schema.global_status
         WHERE VARIABLE_NAME = 'Connection_errors_max_connections') AS refused_max_connections;

-- 3. Accounts defined on the server (who is allowed to connect, and from where).
--    Compare with section 1: a user that connects from a host you do not recognise deserves a look.
SELECT user, host, plugin, account_locked, password_expired
FROM   mysql.user
ORDER  BY user, host;
