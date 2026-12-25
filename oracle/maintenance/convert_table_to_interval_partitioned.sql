/*
 * convert_table_to_interval_partitioned.sql
 *
 * Purpose : Converts an existing table to monthly interval partitioning online and checks the resulting partitions and sizes.
 * Tested  : Oracle 19c (ALTER TABLE ... MODIFY PARTITION BY needs 12.2 or later)
 * Changes : Rebuilds the table as partitioned. Test on a copy first. The ALTER is commented out.
 * Usage   : sqlplus / as sysdba @convert_table_to_interval_partitioned.sql
 *
 * Author  : Mohamed Abouhashem
 */

SET VERIFY OFF
ACCEPT owner     PROMPT 'Table owner: '
ACCEPT tab       PROMPT 'Table name: '
ACCEPT part_col  PROMPT 'Partition key column (DATE or TIMESTAMP): '
ACCEPT first_dt  PROMPT 'Upper bound of the first partition (YYYY-MM-DD): '

-- Step 1: look at the table first. Check size, existing indexes and
-- whether the key column has NULLs (they are not allowed in the key).
SELECT segment_name, ROUND(SUM(bytes)/1024/1024) size_mb
FROM   dba_segments
WHERE  owner = UPPER('&owner') AND segment_name = UPPER('&tab')
GROUP  BY segment_name;

-- Step 2: online conversion. UPDATE INDEXES keeps existing indexes usable.
-- Needs free space of roughly the table size and a maintenance window for
-- very busy tables. All rows older than the first bound land in INIT_PART.
/*
ALTER TABLE &owner..&tab
  MODIFY PARTITION BY RANGE (&part_col)
  INTERVAL (NUMTOYMINTERVAL(1, 'MONTH'))
  (PARTITION init_part VALUES LESS THAN (TIMESTAMP '&first_dt 00:00:00'))
  ONLINE UPDATE INDEXES;
*/

-- Step 3: verify. Interval partitions are created automatically on insert,
-- so the list grows by itself; plan a purge (DROP PARTITION) for old ones.
SELECT partition_name, high_value, interval, num_rows
FROM   dba_tab_partitions
WHERE  table_owner = UPPER('&owner') AND table_name = UPPER('&tab')
ORDER  BY partition_position;

SELECT partition_name, ROUND(bytes/1024/1024, 2) size_mb, tablespace_name
FROM   dba_segments
WHERE  owner = UPPER('&owner') AND segment_name = UPPER('&tab')
ORDER  BY partition_name;
