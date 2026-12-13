/*
 * database_and_table_size.sql
 *
 * Purpose : Show the size of every database, the largest tables in one database, and the oldest table creation time per database.
 * Tested  : MySQL 8.0, MariaDB 10.6
 * Changes : None. Read-only.
 * Usage   : Run in the mysql client. Set @schema_name for the per-table query.
 *           Sizes come from information_schema and are estimates for InnoDB; for exact
 *           numbers compare with the files on disk.
 *
 * Author  : Mohamed Abouhashem
 */

-- 1. Size of each database (data + indexes), largest first
SELECT table_schema                                              AS database_name,
       ROUND(SUM(data_length + index_length) / 1024 / 1024, 1)   AS size_mb,
       ROUND(SUM(data_free) / 1024 / 1024, 1)                    AS free_space_mb
FROM information_schema.tables
GROUP BY table_schema
ORDER BY size_mb DESC;

-- 2. Largest tables in one database
SET @schema_name = '<DB_NAME>';

SELECT table_name,
       table_rows                                                AS approx_rows,
       ROUND(data_length  / 1024 / 1024, 2)                      AS data_mb,
       ROUND(index_length / 1024 / 1024, 2)                      AS index_mb,
       ROUND((data_length + index_length) / 1024 / 1024, 2)      AS total_mb
FROM information_schema.tables
WHERE table_schema = @schema_name
ORDER BY (data_length + index_length) DESC
LIMIT 20;

-- 3. Oldest table creation time per database, a rough "age" of each schema.
--    Views have no create_time of interest, so only base tables are counted.
SELECT table_schema     AS database_name,
       MIN(create_time) AS oldest_table_created
FROM information_schema.tables
WHERE table_type = 'BASE TABLE'
GROUP BY table_schema
ORDER BY oldest_table_created;
