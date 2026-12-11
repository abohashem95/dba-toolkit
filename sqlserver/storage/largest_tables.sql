/*
 * largest_tables.sql
 *
 * Purpose : Rank tables by reserved space with row count, data, index and
 *           unused size, plus totals per schema.
 * Tested  : Written for SQL Server 2012 and later
 * Changes : None. Read-only.
 * Usage   : Run in the target database. Needs VIEW DATABASE STATE.
 *
 * Author  : Mohamed Abouhashem
 */

SET NOCOUNT ON;

DECLARE @Top int = 25;

-- Sizes follow the sp_spaceused definitions. Internal tables (XML, spatial and
-- full-text indexes) are not included. Row counts are metadata, not COUNT(*).
SELECT t.object_id,
       SCHEMA_NAME(t.schema_id) AS schema_name,
       t.name                   AS table_name,
       SUM(CASE WHEN ps.index_id IN (0, 1) THEN ps.row_count ELSE 0 END) AS row_count,
       SUM(ps.reserved_page_count) AS reserved_pages,
       SUM(ps.used_page_count)     AS used_pages,
       SUM(ps.lob_used_page_count + ps.row_overflow_used_page_count
           + CASE WHEN ps.index_id IN (0, 1) THEN ps.in_row_data_page_count ELSE 0 END)
                                   AS data_pages
  INTO #size
  FROM sys.tables AS t
  JOIN sys.dm_db_partition_stats AS ps ON ps.object_id = t.object_id
 WHERE t.is_ms_shipped = 0
 GROUP BY t.object_id, t.schema_id, t.name;

-- 1. Largest tables. Pages are 8 KB, so pages / 128 = MB.
SELECT TOP (@Top)
       schema_name,
       table_name,
       row_count,
       CAST(reserved_pages / 128.0 AS decimal(18, 1))                 AS reserved_mb,
       CAST(data_pages / 128.0 AS decimal(18, 1))                     AS data_mb,
       CAST((used_pages - data_pages) / 128.0 AS decimal(18, 1))      AS index_mb,
       CAST((reserved_pages - used_pages) / 128.0 AS decimal(18, 1))  AS unused_mb,
       CAST(100.0 * reserved_pages
            / NULLIF(SUM(reserved_pages) OVER (), 0) AS decimal(5, 1)) AS pct_of_all_tables
  FROM #size
 ORDER BY reserved_pages DESC;

-- 2. Totals per schema
SELECT schema_name,
       COUNT(*)                                                     AS tables,
       SUM(row_count)                                               AS row_count,
       CAST(SUM(reserved_pages) / 128.0 AS decimal(18, 1))          AS reserved_mb,
       CAST(SUM(reserved_pages - used_pages) / 128.0 AS decimal(18, 1)) AS unused_mb
  FROM #size
 GROUP BY schema_name
 ORDER BY SUM(reserved_pages) DESC;

DROP TABLE #size;
