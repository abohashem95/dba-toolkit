/*
 * change_database_collation.sql
 *
 * Purpose : Change a database default collation safely: pre-checks for blockers,
 *           the guarded ALTER, and a list of columns still on the old collation.
 * Tested  : Written for SQL Server 2016 and later
 * Changes : Sections 1, 2 and 4 are read-only. Section 3 changes the database
 *           collation and disconnects users; it is commented out on purpose.
 * Usage   : Replace <DB_NAME> and <NEW_COLLATION> (for example Arabic_CI_AI),
 *           then run section by section.
 *
 * WARNING : Take and verify a full backup first, and rehearse on a restored copy.
 *           ALTER DATABASE ... COLLATE changes the database default and system
 *           metadata only. Existing user table columns keep their old collation.
 *
 * Author  : Mohamed Abouhashem
 */

USE [<DB_NAME>];
GO

-- 1. Current collations. A database that differs from the server (tempdb) can
--    raise "collation conflict" errors when joining to temporary tables.
SELECT CONVERT(sysname, SERVERPROPERTY('Collation'))             AS server_collation,
       CONVERT(sysname, DATABASEPROPERTYEX(DB_NAME(), 'Collation')) AS database_collation,
       COLLATIONPROPERTY(N'<NEW_COLLATION>', 'CodePage')         AS new_code_page; -- NULL = bad name

-- 2. Objects that commonly block the ALTER (drop and recreate them afterwards)
SELECT OBJECT_SCHEMA_NAME(m.object_id) AS schema_name,
       OBJECT_NAME(m.object_id)        AS object_name,
       o.type_desc,
       N'schema-bound module'          AS reason
  FROM sys.sql_modules AS m
  JOIN sys.objects     AS o ON o.object_id = m.object_id
 WHERE m.is_schema_bound = 1
UNION ALL
SELECT OBJECT_SCHEMA_NAME(cc.object_id), OBJECT_NAME(cc.object_id),
       N'COMPUTED_COLUMN', cc.name
  FROM sys.computed_columns AS cc
 WHERE OBJECTPROPERTY(cc.object_id, 'IsMSShipped') = 0
UNION ALL
SELECT OBJECT_SCHEMA_NAME(ck.parent_object_id), OBJECT_NAME(ck.parent_object_id),
       N'CHECK_CONSTRAINT', ck.name
  FROM sys.check_constraints AS ck
 ORDER BY schema_name, object_name;
GO

-- 3. Change the default collation (maintenance window only)
/*
USE [master];
GO
ALTER DATABASE [<DB_NAME>] SET SINGLE_USER WITH ROLLBACK IMMEDIATE;  -- kills sessions
GO
ALTER DATABASE [<DB_NAME>] COLLATE <NEW_COLLATION>;
GO
-- Run this even if the ALTER above failed
ALTER DATABASE [<DB_NAME>] SET MULTI_USER;
GO
*/

-- 4. Columns that still differ, with a draft ALTER for each.
--    Indexes, keys, statistics and constraints on a column must be dropped
--    before altering it. Review every statement before running it.
USE [<DB_NAME>];
GO
SELECT s.name AS schema_name,
       t.name AS table_name,
       c.name AS column_name,
       c.collation_name,
       N'ALTER TABLE ' + QUOTENAME(s.name) + N'.' + QUOTENAME(t.name)
       + N' ALTER COLUMN ' + QUOTENAME(c.name) + N' ' + TYPE_NAME(c.system_type_id)
       + N'(' + CASE
                    WHEN c.max_length = -1 THEN N'max'
                    WHEN TYPE_NAME(c.system_type_id) IN (N'nchar', N'nvarchar')
                         THEN CAST(c.max_length / 2 AS nvarchar(10))
                    ELSE CAST(c.max_length AS nvarchar(10))
                END + N')'
       + N' COLLATE <NEW_COLLATION> '
       + CASE WHEN c.is_nullable = 1 THEN N'NULL;' ELSE N'NOT NULL;' END AS draft_statement
  FROM sys.columns AS c
  JOIN sys.tables  AS t ON t.object_id = c.object_id
  JOIN sys.schemas AS s ON s.schema_id = t.schema_id
 WHERE t.is_ms_shipped = 0
   AND c.is_computed = 0
   AND c.user_type_id = c.system_type_id          -- skips alias types
   AND TYPE_NAME(c.system_type_id) IN (N'char', N'varchar', N'nchar', N'nvarchar')
   AND c.collation_name <> N'<NEW_COLLATION>'
 ORDER BY s.name, t.name, c.column_id;
GO
