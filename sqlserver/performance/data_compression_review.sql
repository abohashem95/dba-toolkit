/*
 * data_compression_review.sql
 *
 * Purpose : Find large uncompressed tables and indexes, estimate ROW and PAGE
 *           savings, and check the update/scan mix before compressing.
 * Tested  : Written for SQL Server 2016 SP1 and later (all editions)
 * Changes : Sections 1-3 change nothing (the estimate samples into tempdb).
 *           Section 4 rebuilds objects and is commented out on purpose.
 * Usage   : Run in the target database. Set @Schema and @Table from the result
 *           of section 1.
 *
 * Author  : Mohamed Abouhashem
 */

SET NOCOUNT ON;

DECLARE @Schema sysname = N'<SCHEMA>';
DECLARE @Table  sysname = N'<TABLE>';

-- 1. Largest tables and indexes with their current compression
SELECT TOP (30)
       s.name                                             AS schema_name,
       t.name                                             AS table_name,
       ISNULL(i.name, N'(heap)')                          AS index_name,
       i.type_desc,
       p.data_compression_desc                            AS compression,
       COUNT(*)                                           AS partitions,
       SUM(ps.row_count)                                  AS row_count,
       CAST(SUM(ps.reserved_page_count) / 128.0 AS decimal(18, 1)) AS reserved_mb,
       CAST(SUM(ps.used_page_count)     / 128.0 AS decimal(18, 1)) AS used_mb
  FROM sys.tables  AS t
  JOIN sys.schemas AS s  ON s.schema_id = t.schema_id
  JOIN sys.indexes AS i  ON i.object_id = t.object_id
  JOIN sys.partitions AS p
    ON p.object_id = i.object_id AND p.index_id = i.index_id
  JOIN sys.dm_db_partition_stats AS ps ON ps.partition_id = p.partition_id
 WHERE t.is_ms_shipped = 0
 GROUP BY s.name, t.name, i.name, i.type_desc, p.data_compression_desc
 ORDER BY reserved_mb DESC;

-- 2. Estimated savings for one table, all indexes and partitions
EXEC sys.sp_estimate_data_compression_savings
     @schema_name = @Schema, @object_name = @Table,
     @index_id = NULL, @partition_number = NULL, @data_compression = N'ROW';

EXEC sys.sp_estimate_data_compression_savings
     @schema_name = @Schema, @object_name = @Table,
     @index_id = NULL, @partition_number = NULL, @data_compression = N'PAGE';

-- 3. Workload mix since the metadata was cached (reset by restarts).
--    PAGE suits scan-heavy, rarely updated data; prefer ROW when updates are
--    frequent, because PAGE costs more CPU.
SELECT i.name AS index_name,
       o.partition_number,
       CAST(100.0 * o.leaf_update_count / x.total_ops AS decimal(5, 1)) AS update_pct,
       CAST(100.0 * o.range_scan_count  / x.total_ops AS decimal(5, 1)) AS scan_pct,
       x.total_ops
  FROM sys.dm_db_index_operational_stats(
           DB_ID(), OBJECT_ID(QUOTENAME(@Schema) + N'.' + QUOTENAME(@Table)),
           NULL, NULL) AS o
  JOIN sys.indexes AS i
    ON i.object_id = o.object_id AND i.index_id = o.index_id
 CROSS APPLY (SELECT NULLIF(o.leaf_insert_count + o.leaf_update_count
                          + o.leaf_delete_count + o.leaf_page_merge_count
                          + o.range_scan_count  + o.singleton_lookup_count, 0)
                     AS total_ops) AS x
 WHERE OBJECT_ID(QUOTENAME(@Schema) + N'.' + QUOTENAME(@Table)) IS NOT NULL
 ORDER BY i.index_id, o.partition_number;

/*
 * 4. Apply (maintenance window)
 *    A rebuild needs free space and transaction log. Without ONLINE = ON it
 *    blocks access to the table; ONLINE rebuilds need Enterprise Edition or
 *    Azure SQL.
 *
 *    -- heap or clustered index data
 *    ALTER TABLE [<SCHEMA>].[<TABLE>] REBUILD WITH (DATA_COMPRESSION = PAGE);
 *
 *    -- each nonclustered index, choosing ROW or PAGE from sections 2 and 3
 *    ALTER INDEX [<INDEX_NAME>] ON [<SCHEMA>].[<TABLE>]
 *    REBUILD WITH (DATA_COMPRESSION = PAGE);
 */
