/*
 * table_row_counts.sql
 *
 * Purpose : List user tables with row count and reserved/used space, largest first, without scanning the tables.
 * Tested  : Written for SQL Server 2012 and later
 * Changes : None. Read-only.
 * Usage   : Run in the target database. Counts come from sys.dm_db_partition_stats
 *           and are approximate while heavy DML is running.
 *
 * Author  : Mohamed Abouhashem
 */

SET NOCOUNT ON;

-- Only heap (index_id 0) or clustered index (1) rows are counted, so that
-- nonclustered indexes do not multiply the row count.
SELECT s.name                                        AS schema_name,
       t.name                                        AS table_name,
       SUM(CASE WHEN ps.index_id < 2 THEN ps.row_count ELSE 0 END) AS row_count,
       CAST(SUM(ps.reserved_page_count) * 8 / 1024.0 AS decimal(18,2)) AS reserved_mb,
       CAST(SUM(ps.used_page_count)     * 8 / 1024.0 AS decimal(18,2)) AS used_mb
FROM sys.tables AS t
JOIN sys.schemas AS s
  ON s.schema_id = t.schema_id
JOIN sys.dm_db_partition_stats AS ps
  ON ps.object_id = t.object_id
WHERE t.is_ms_shipped = 0
GROUP BY s.name, t.name
ORDER BY row_count DESC, schema_name, table_name;
