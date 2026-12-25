/*
 * stats_last_analyzed.sql
 *
 * Purpose : Shows how fresh optimizer statistics are, per schema, table, partition, column and index.
 * Tested  : Oracle 19c
 * Changes : None. Read-only.
 * Usage   : sqlplus / as sysdba @stats_last_analyzed.sql   (edit the DEFINE lines first)
 *
 * Author  : Mohamed Abouhashem
 */

DEFINE v_owner = '<SCHEMA>'
DEFINE v_table = '<TABLE_NAME>'

SET LINESIZE 200 PAGESIZE 100
COL owner           FOR A20
COL table_name      FOR A30
COL partition_name  FOR A30
COL column_name     FOR A30
COL index_name      FOR A30

PROMPT == 1. Oldest and newest stats per schema (excluding Oracle-maintained schemas)
SELECT t.owner,
       MIN(t.last_analyzed) AS oldest_stats,
       MAX(t.last_analyzed) AS newest_stats,
       COUNT(*) AS tables,
       SUM(CASE WHEN t.last_analyzed IS NULL THEN 1 ELSE 0 END) AS tables_without_stats
FROM   dba_tables t
WHERE  t.owner NOT IN (SELECT username FROM dba_users WHERE oracle_maintained = 'Y')
GROUP  BY t.owner
ORDER  BY t.owner;

PROMPT == 2. Table
SELECT owner, table_name, num_rows, TO_CHAR(last_analyzed, 'YYYY-MM-DD HH24:MI:SS') AS last_analyzed, stale_stats
FROM   dba_tab_statistics
WHERE  owner = UPPER('&v_owner') AND table_name = UPPER('&v_table') AND partition_name IS NULL;

PROMPT == 3. Partitions
SELECT table_name, partition_name, num_rows, TO_CHAR(last_analyzed, 'YYYY-MM-DD HH24:MI:SS') AS last_analyzed
FROM   dba_tab_partitions
WHERE  table_owner = UPPER('&v_owner') AND table_name = UPPER('&v_table')
ORDER  BY partition_position;

PROMPT == 4. Columns (histogram type shows where column stats are collected)
SELECT table_name, column_name, histogram, num_distinct, TO_CHAR(last_analyzed, 'YYYY-MM-DD HH24:MI:SS') AS last_analyzed
FROM   dba_tab_col_statistics
WHERE  owner = UPPER('&v_owner') AND table_name = UPPER('&v_table')
ORDER  BY column_name;

PROMPT == 5. Indexes
SELECT table_name, index_name, TO_CHAR(last_analyzed, 'YYYY-MM-DD HH24:MI:SS') AS last_analyzed
FROM   dba_indexes
WHERE  table_owner = UPPER('&v_owner') AND table_name = UPPER('&v_table')
ORDER  BY index_name;

PROMPT == 6. Tables flagged stale (flush monitoring info first: EXEC DBMS_STATS.FLUSH_DATABASE_MONITORING_INFO)
SELECT owner, table_name, num_rows, TO_CHAR(last_analyzed, 'YYYY-MM-DD HH24:MI:SS') AS last_analyzed
FROM   dba_tab_statistics
WHERE  owner = UPPER('&v_owner') AND stale_stats = 'YES' AND partition_name IS NULL
ORDER  BY last_analyzed;
