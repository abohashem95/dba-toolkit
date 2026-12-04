/*
 * superset_query_usage.sql
 *
 * Purpose : Report SQL Lab usage and audit data-changing statements from the Apache Superset metadata database.
 * Tested  : Superset 4.x / 5.x with a PostgreSQL 15-17 metadata database
 * Changes : None. Read-only (the COPY example writes a file on the DB server and is commented out).
 * Usage   : Connect to the Superset metadata database (psql -d <SUPERSET_DB>) and run the sections you need.
 *           Replace the <PLACEHOLDERS>. Server-side COPY needs superuser or pg_write_server_files;
 *           from a client use \copy instead.
 *
 * Author  : Mohamed Abouhashem
 */

-- 1) Monthly growth: SQL Lab queries per month
SELECT date_trunc('month', changed_on) AS month,
       count(*)                        AS total_queries
FROM   query
GROUP  BY 1
ORDER  BY 1;

-- 2) Most used database per month
WITH monthly_db_usage AS (
    SELECT date_trunc('month', q.changed_on) AS month,
           d.database_name,
           count(*)                          AS total_queries
    FROM   query q
    JOIN   dbs d ON d.id = q.database_id
    GROUP  BY 1, 2
), ranked AS (
    SELECT month, database_name, total_queries,
           rank() OVER (PARTITION BY month ORDER BY total_queries DESC) AS rnk
    FROM   monthly_db_usage
)
SELECT month, database_name, total_queries
FROM   ranked
WHERE  rnk = 1
ORDER  BY month;

-- 3) Top 3 databases in the previous calendar month
SELECT d.database_name,
       count(*) AS total_queries
FROM   query q
JOIN   dbs d ON d.id = q.database_id
WHERE  q.changed_on >= date_trunc('month', CURRENT_DATE - INTERVAL '1 month')
  AND  q.changed_on <  date_trunc('month', CURRENT_DATE)
GROUP  BY d.database_name
ORDER  BY total_queries DESC
LIMIT  3;

-- 4) Queries per database for one year (set the year)
SELECT d.database_name,
       count(*) AS total_queries
FROM   query q
JOIN   dbs d ON d.id = q.database_id
WHERE  q.changed_on >= DATE '<YYYY>-01-01'
  AND  q.changed_on <  DATE '<YYYY>-01-01' + INTERVAL '1 year'
GROUP  BY d.database_name
ORDER  BY total_queries DESC;

-- 5) Audit: successful INSERT / UPDATE / DELETE statements run from SQL Lab.
--    Timestamps are stored in UTC; set the offset for your local time zone.
SELECT u.username,
       q.executed_sql,
       to_char(q.changed_on + INTERVAL '<UTC_OFFSET_HOURS> hours', 'YYYY-MM-DD HH24:MI:SS') AS changed_on_local,
       q.status,
       d.database_name
FROM   query q
JOIN   ab_user u ON u.id = q.user_id
JOIN   dbs d     ON d.id = q.database_id
WHERE  upper(split_part(btrim(q.executed_sql), ' ', 1)) IN ('INSERT', 'UPDATE', 'DELETE')
  AND  q.status = 'success'
  AND  q.changed_on >= DATE '<YYYY>-01-01'
ORDER  BY q.changed_on DESC;

-- 6) Same audit limited to the members of one role (find the id first: SELECT id, name FROM ab_role;)
SELECT u.username,
       q.executed_sql,
       q.changed_on,
       d.database_name
FROM   query q
JOIN   ab_user u       ON u.id = q.user_id
JOIN   dbs d           ON d.id = q.database_id
JOIN   ab_user_role ur ON ur.user_id = u.id
WHERE  ur.role_id = <ROLE_ID>
  AND  upper(split_part(btrim(q.executed_sql), ' ', 1)) IN ('INSERT', 'UPDATE', 'DELETE')
  AND  q.status = 'success'
ORDER  BY q.changed_on DESC;

-- 7) Export to CSV from psql (client side, no superuser needed)
-- \copy (SELECT d.database_name, count(*) AS total_queries FROM query q JOIN dbs d ON d.id = q.database_id GROUP BY d.database_name ORDER BY 2 DESC) TO '<EXPORT_FILE>.csv' WITH (FORMAT csv, HEADER)
