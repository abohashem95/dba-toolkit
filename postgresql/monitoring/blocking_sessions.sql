/*
 * blocking_sessions.sql
 *
 * Purpose : Find who is blocking whom, what they are running, and for
 *           how long. First thing to run when users report "the app hangs".
 * Tested  : PostgreSQL 12 - 17 (needs 9.6+ for pg_blocking_pids)
 * Changes : None. Read-only. (Kill commands at the end are commented out.)
 * Usage   : psql -d <DB_NAME> -f blocking_sessions.sql
 *
 * Author  : Mohamed Abouhashem
 */

\echo '=== 1. Blocked sessions and the sessions blocking them ==='
SELECT blocked.pid                                   AS blocked_pid,
       blocked.usename                               AS blocked_user,
       now() - blocked.query_start                   AS blocked_for,
       left(blocked.query, 80)                       AS blocked_query,
       blocking.pid                                  AS blocking_pid,
       blocking.usename                              AS blocking_user,
       blocking.state                                AS blocking_state,
       now() - blocking.xact_start                   AS blocking_xact_age,
       left(blocking.query, 80)                      AS blocking_query
FROM   pg_stat_activity AS blocked
JOIN   pg_stat_activity AS blocking
       ON blocking.pid = ANY (pg_blocking_pids(blocked.pid))
ORDER  BY blocked_for DESC;

\echo '=== 2. Root blockers (block others, are not blocked themselves) ==='
SELECT a.pid,
       a.usename,
       a.application_name,
       a.client_addr,
       a.state,
       now() - a.xact_start   AS xact_age,
       left(a.query, 100)     AS query
FROM   pg_stat_activity a
WHERE  a.pid IN (SELECT unnest(pg_blocking_pids(pid)) FROM pg_stat_activity)
AND    cardinality(pg_blocking_pids(a.pid)) = 0;

\echo '=== 3. Lock requests that are waiting ==='
SELECT l.pid,
       l.locktype,
       l.relation::regclass  AS relation,
       l.mode,
       now() - a.query_start AS waiting_for,
       left(a.query, 80)     AS query
FROM   pg_locks l
JOIN   pg_stat_activity a ON a.pid = l.pid
WHERE  NOT l.granted
ORDER  BY waiting_for DESC;

\echo '=== 4. Longest open transactions (incl. idle in transaction) ==='
SELECT pid,
       usename,
       state,
       now() - xact_start    AS xact_age,
       left(query, 80)       AS last_query
FROM   pg_stat_activity
WHERE  xact_start IS NOT NULL
AND    pid <> pg_backend_pid()
ORDER  BY xact_age DESC
LIMIT  20;

\echo '=== 5. Deadlocks since stats reset, per database ==='
SELECT datname, deadlocks, stats_reset
FROM   pg_stat_database
WHERE  datname IS NOT NULL
ORDER  BY deadlocks DESC;

/*
 * To release a blocker, try the gentle option first:
 *   SELECT pg_cancel_backend(<pid>);     -- cancels the running query
 *   SELECT pg_terminate_backend(<pid>);  -- ends the whole session
 *
 * Long "idle in transaction" sessions are usually an application bug.
 * Consider setting idle_in_transaction_session_timeout.
 */
