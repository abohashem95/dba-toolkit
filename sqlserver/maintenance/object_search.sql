/*
 * object_search.sql
 *
 * Purpose : Search a database for objects, constraints, columns and code by
 *           name, and list recently changed procedures, views and functions.
 * Tested  : Written for SQL Server 2012 and later
 * Changes : None. Read-only.
 * Usage   : Run in the target database. Set @Name and @Days. Without VIEW
 *           DEFINITION permission some objects and definitions are hidden.
 *
 * Author  : Mohamed Abouhashem
 */

SET NOCOUNT ON;

DECLARE @Name nvarchar(128) = N'<NAME>';  -- part of a name or of the code
DECLARE @Days int           = 7;          -- look-back for section 5

-- Escape LIKE wildcards: "_" is common in object names and would otherwise
-- match any character.
DECLARE @Like nvarchar(400) =
    N'%' + REPLACE(REPLACE(REPLACE(@Name, N'[', N'[[]'), N'_', N'[_]'), N'%', N'[%]') + N'%';

-- 1. Objects of any type (tables, procedures, constraints, triggers, ...)
SELECT SCHEMA_NAME(o.schema_id)      AS schema_name,
       o.name                        AS object_name,
       o.type_desc,
       OBJECT_NAME(o.parent_object_id) AS parent_object,
       o.create_date,
       o.modify_date
  FROM sys.objects AS o
 WHERE o.name LIKE @Like
 ORDER BY o.type_desc, schema_name, o.name;

-- 2. Constraints that match by their own name or their table's name.
--    Table-level check constraints have no single column, hence the LEFT JOIN.
SELECT x.constraint_type,
       OBJECT_SCHEMA_NAME(x.parent_object_id) AS schema_name,
       OBJECT_NAME(x.parent_object_id)        AS table_name,
       c.name                                 AS column_name,
       x.constraint_name,
       x.definition,
       x.is_disabled,
       x.is_not_trusted
  FROM (SELECT 'CHECK' AS constraint_type, parent_object_id, parent_column_id,
               name AS constraint_name, definition, is_disabled, is_not_trusted
          FROM sys.check_constraints
        UNION ALL
        SELECT 'DEFAULT', parent_object_id, parent_column_id,
               name, definition, NULL, NULL
          FROM sys.default_constraints) AS x
  LEFT JOIN sys.columns AS c
    ON c.object_id = x.parent_object_id AND c.column_id = x.parent_column_id
 WHERE x.constraint_name LIKE @Like
    OR OBJECT_NAME(x.parent_object_id) LIKE @Like
 ORDER BY schema_name, table_name, x.constraint_type, x.constraint_name;

SELECT f.name                                       AS foreign_key,
       OBJECT_SCHEMA_NAME(f.parent_object_id)       AS child_schema,
       OBJECT_NAME(f.parent_object_id)              AS child_table,
       COL_NAME(k.parent_object_id, k.parent_column_id)         AS child_column,
       OBJECT_SCHEMA_NAME(f.referenced_object_id)   AS parent_schema,
       OBJECT_NAME(f.referenced_object_id)          AS parent_table,
       COL_NAME(k.referenced_object_id, k.referenced_column_id) AS parent_column,
       f.delete_referential_action_desc             AS on_delete,
       f.update_referential_action_desc             AS on_update,
       f.is_disabled,
       f.is_not_trusted
  FROM sys.foreign_keys        AS f
  JOIN sys.foreign_key_columns AS k ON k.constraint_object_id = f.object_id
 WHERE f.name LIKE @Like
    OR OBJECT_NAME(f.parent_object_id) LIKE @Like
    OR OBJECT_NAME(f.referenced_object_id) LIKE @Like
 ORDER BY f.name, k.constraint_column_id;

-- 3. Columns by name, with a readable data type
SELECT OBJECT_SCHEMA_NAME(c.object_id) AS schema_name,
       OBJECT_NAME(c.object_id)        AS object_name,
       o.type_desc,
       c.column_id,
       c.name                          AS column_name,
       TYPE_NAME(c.user_type_id)       AS data_type,
       CASE
            WHEN TYPE_NAME(c.user_type_id) IN (N'nvarchar', N'nchar')
                 THEN ISNULL(CAST(NULLIF(c.max_length, -1) / 2 AS varchar(10)), 'max')
            WHEN TYPE_NAME(c.user_type_id) IN (N'varchar', N'char', N'varbinary', N'binary')
                 THEN ISNULL(CAST(NULLIF(c.max_length, -1) AS varchar(10)), 'max')
            WHEN TYPE_NAME(c.user_type_id) IN (N'decimal', N'numeric')
                 THEN CAST(c.precision AS varchar(10)) + ',' + CAST(c.scale AS varchar(10))
       END                             AS type_size,
       c.is_nullable,
       c.collation_name
  FROM sys.columns AS c
  JOIN sys.objects AS o ON o.object_id = c.object_id
 WHERE o.is_ms_shipped = 0
   AND c.name LIKE @Like
 ORDER BY schema_name, object_name, c.column_id;

-- 4. Code that mentions the text (encrypted modules cannot be searched)
SELECT OBJECT_SCHEMA_NAME(m.object_id) AS schema_name,
       o.name                          AS object_name,
       o.type_desc,
       o.modify_date
  FROM sys.sql_modules AS m
  JOIN sys.objects     AS o ON o.object_id = m.object_id
 WHERE m.definition LIKE @Like
 ORDER BY o.type_desc, schema_name, o.name;

-- 5. Modules created or altered recently. SQL Server keeps only the last
--    modify date, not who made the change or what it was.
SELECT SCHEMA_NAME(o.schema_id) AS schema_name,
       o.name                   AS object_name,
       o.type_desc,
       o.create_date,
       o.modify_date
  FROM sys.objects AS o
 WHERE o.is_ms_shipped = 0
   AND o.type IN ('P', 'PC', 'V', 'FN', 'IF', 'TF', 'FS', 'FT', 'TR')
   AND o.modify_date >= DATEADD(DAY, -@Days, GETDATE())
 ORDER BY o.modify_date DESC;
