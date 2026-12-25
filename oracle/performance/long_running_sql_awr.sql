/*
 * long_running_sql_awr.sql
 *
 * Purpose : Finds SQL statements that consumed a lot of elapsed time in AWR history, and shows what a given user was running in a time window (ASH).
 * Tested  : Oracle 19c
 * Changes : None. Read-only.
 * Usage   : sqlplus / as sysdba @long_running_sql_awr.sql   (edit the DEFINE lines first)
 *
 * Author  : Mohamed Abouhashem
 *
 * Note    : Both queries read AWR/ASH views (DBA_HIST_*), which require the
 *           Oracle Diagnostics Pack license. Check your licensing first.
 */

DEFINE v_min_seconds = 3600
DEFINE v_schema      = '<SCHEMA>'
DEFINE v_from_time   = '<YYYY-MM-DD HH24:MI>'
DEFINE v_to_time     = '<YYYY-MM-DD HH24:MI>'

SET LINESIZE 250 PAGESIZE 100 VERIFY OFF
COL schema_name   FOR A20
COL sql_text      FOR A80 TRUNC
COL username      FOR A20
COL program       FOR A30
COL machine       FOR A25
COL module        FOR A30

PROMPT == 1. Statements whose elapsed time in one AWR snapshot interval exceeded &v_min_seconds seconds
-- elapsed_time_delta is the time spent inside that snapshot interval only;
-- the *_total columns are cumulative since the cursor was loaded, so they
-- would repeat the same SQL in every snapshot and inflate the result.
SELECT ss.begin_interval_time,
       ss.end_interval_time,
       st.sql_id,
       st.parsing_schema_name                   AS schema_name,
       ROUND(st.elapsed_time_delta / 1e6)       AS elapsed_seconds,
       st.executions_delta                      AS executions,
       DBMS_LOB.SUBSTR(tx.sql_text, 4000, 1)    AS sql_text
FROM   dba_hist_sqlstat   st
JOIN   dba_hist_snapshot  ss ON  ss.snap_id         = st.snap_id
                             AND ss.dbid            = st.dbid
                             AND ss.instance_number = st.instance_number
JOIN   dba_hist_sqltext   tx ON  tx.sql_id = st.sql_id
                             AND tx.dbid   = st.dbid
WHERE  st.elapsed_time_delta / 1e6 >= &v_min_seconds
-- AND st.parsing_schema_name = '&v_schema'
-- AND ss.begin_interval_time >= TIMESTAMP '2000-01-01 00:00:00'   -- edit the date
ORDER  BY ss.end_interval_time DESC;

PROMPT
PROMPT == 2. What a schema was running between two points in time (ASH samples, about 10 s apart)
-- Each row is one sampled session. Many rows for one SQL_ID means it ran for a long time.
SELECT h.sample_time,
       u.username,
       h.program,
       h.machine,
       h.module,
       h.sql_id,
       DBMS_LOB.SUBSTR(s.sql_text, 200, 1) AS sql_text
FROM   dba_hist_active_sess_history h
JOIN   dba_users                    u ON u.user_id = h.user_id
LEFT   JOIN dba_hist_sqltext        s ON s.sql_id  = h.sql_id
                                     AND s.dbid    = h.dbid
WHERE  h.sample_time BETWEEN TO_TIMESTAMP('&v_from_time', 'YYYY-MM-DD HH24:MI')
                         AND TO_TIMESTAMP('&v_to_time',   'YYYY-MM-DD HH24:MI')
AND    u.username = UPPER('&v_schema')
ORDER  BY h.sample_time;
