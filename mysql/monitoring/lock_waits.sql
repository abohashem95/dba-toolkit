/*
 * lock_waits.sql
 *
 * Purpose : Find who is blocking whom in MySQL, list long-running transactions and open tables in use.
 * Tested  : MySQL 8.0 (performance_schema.data_lock_waits and sys.innodb_lock_waits exist in 8.0 only)
 * Changes : None. Read-only. The KILL statement at the end is commented out on purpose.
 * Usage   : Run section by section in the mysql client with an account that can read
 *           performance_schema and sys (for example a monitoring or DBA account).
 *
 * Author  : Mohamed Abouhashem
 */

-- 1. Blocking chains: waiting session, the session holding the lock, and the statements involved.
--    sys.innodb_lock_waits already joins data_lock_waits, data_locks and innodb_trx for us.
SELECT wait_started,
       wait_age,
       locked_table,
       locked_type,
       waiting_pid,
       waiting_query,
       blocking_pid,
       blocking_query,
       sql_kill_blocking_query        -- generated text only; nothing is executed
FROM sys.innodb_lock_waits
ORDER BY wait_started;

-- 2. Open transactions, oldest first. A transaction that has been open for minutes and
--    shows trx_rows_modified > 0 is the usual culprit behind a lock pile-up.
SELECT trx_id,
       trx_mysql_thread_id            AS processlist_id,
       trx_state,
       trx_started,
       TIMESTAMPDIFF(SECOND, trx_started, NOW()) AS open_seconds,
       trx_rows_locked,
       trx_rows_modified,
       LEFT(trx_query, 200)           AS current_query
FROM information_schema.innodb_trx
ORDER BY trx_started;

-- 3. Tables that are currently in use or locked (works on MySQL and MariaDB).
SHOW OPEN TABLES WHERE In_use > 0;

-- 4. Who is connected and what are they running (a sleeping session can still hold locks).
SELECT id, user, host, db, command, time AS seconds, state, LEFT(info, 200) AS query_text
FROM information_schema.processlist
WHERE command <> 'Daemon'
ORDER BY time DESC;

-- 5. Deadlock details: read the LATEST DETECTED DEADLOCK section of the output.
SHOW ENGINE INNODB STATUS\G

-- 6. Ending a blocker is a last resort. Confirm the processlist id from section 1 or 2
--    first, check what that session is doing, and tell the application owner.
--    The transaction is rolled back, which can itself take time if it changed many rows.
-- KILL <PROCESSLIST_ID>;
