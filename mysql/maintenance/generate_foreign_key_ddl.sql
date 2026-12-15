/*
 * generate_foreign_key_ddl.sql
 *
 * Purpose : Generate the DROP, ADD and orphan-check statements for all foreign keys of a database, for reloads and migrations.
 * Tested  : MySQL 8.0
 * Changes : None. Read-only. It only prints SQL; you review and run the output yourself.
 * Usage   : Generate and SAVE the "add" script BEFORE you drop anything:
 *             mysql -N -r --init-command="SET @db='<DB_NAME>', @mode='add'"   < generate_foreign_key_ddl.sql > fk_add.sql
 *             mysql -N -r --init-command="SET @db='<DB_NAME>', @mode='drop'"  < generate_foreign_key_ddl.sql > fk_drop.sql
 *             mysql -N -r --init-command="SET @db='<DB_NAME>', @mode='check'" < generate_foreign_key_ddl.sql > fk_check.sql
 *
 * Author  : Mohamed Abouhashem
 */

-- Composite keys are kept as one constraint (columns in their original order), ON DELETE / ON UPDATE
-- rules are preserved, and keys in OTHER databases that reference this one are included.

SET @db   = COALESCE(@db, '<DB_NAME>');
SET @mode = COALESCE(@mode, 'add');
SET SESSION group_concat_max_len = 65535;

-- ---------------------------------------------------------------------------
-- mode = add
-- ---------------------------------------------------------------------------
SELECT CONCAT(
         'ALTER TABLE `', k.CONSTRAINT_SCHEMA, '`.`', k.TABLE_NAME, '` ADD CONSTRAINT `', k.CONSTRAINT_NAME,
         '` FOREIGN KEY (',
         GROUP_CONCAT('`', k.COLUMN_NAME, '`' ORDER BY k.ORDINAL_POSITION SEPARATOR ', '),
         ') REFERENCES `', k.REFERENCED_TABLE_SCHEMA, '`.`', k.REFERENCED_TABLE_NAME, '` (',
         GROUP_CONCAT('`', k.REFERENCED_COLUMN_NAME, '`' ORDER BY k.ORDINAL_POSITION SEPARATOR ', '),
         ') ON DELETE ', r.DELETE_RULE, ' ON UPDATE ', r.UPDATE_RULE, ';') AS ddl
FROM information_schema.KEY_COLUMN_USAGE k
JOIN information_schema.REFERENTIAL_CONSTRAINTS r
  ON  r.CONSTRAINT_SCHEMA = k.CONSTRAINT_SCHEMA
  AND r.TABLE_NAME        = k.TABLE_NAME
  AND r.CONSTRAINT_NAME   = k.CONSTRAINT_NAME
WHERE @mode = 'add'
  AND k.REFERENCED_TABLE_NAME IS NOT NULL
  AND (k.CONSTRAINT_SCHEMA = @db OR k.REFERENCED_TABLE_SCHEMA = @db)
GROUP BY k.CONSTRAINT_SCHEMA, k.TABLE_NAME, k.CONSTRAINT_NAME,
         k.REFERENCED_TABLE_SCHEMA, k.REFERENCED_TABLE_NAME, r.DELETE_RULE, r.UPDATE_RULE
ORDER BY k.CONSTRAINT_SCHEMA, k.TABLE_NAME, k.CONSTRAINT_NAME;

-- ---------------------------------------------------------------------------
-- mode = drop
-- ---------------------------------------------------------------------------
SELECT CONCAT('ALTER TABLE `', CONSTRAINT_SCHEMA, '`.`', TABLE_NAME,
              '` DROP FOREIGN KEY `', CONSTRAINT_NAME, '`;') AS ddl
FROM information_schema.REFERENTIAL_CONSTRAINTS
WHERE @mode = 'drop'
  AND (CONSTRAINT_SCHEMA = @db OR UNIQUE_CONSTRAINT_SCHEMA = @db)
ORDER BY CONSTRAINT_SCHEMA, TABLE_NAME, CONSTRAINT_NAME;

-- ---------------------------------------------------------------------------
-- mode = check
-- Adding a key with FOREIGN_KEY_CHECKS = 0 does NOT validate the existing rows.
-- Run these after the load: every count must be 0.
-- ---------------------------------------------------------------------------
SELECT CONCAT(
         'SELECT ''', k.CONSTRAINT_NAME, ''' AS fk_name, COUNT(*) AS orphan_rows FROM `',
         k.CONSTRAINT_SCHEMA, '`.`', k.TABLE_NAME, '` c LEFT JOIN `',
         k.REFERENCED_TABLE_SCHEMA, '`.`', k.REFERENCED_TABLE_NAME, '` p ON ',
         GROUP_CONCAT('p.`', k.REFERENCED_COLUMN_NAME, '` = c.`', k.COLUMN_NAME, '`'
                      ORDER BY k.ORDINAL_POSITION SEPARATOR ' AND '),
         ' WHERE ',
         GROUP_CONCAT('c.`', k.COLUMN_NAME, '` IS NOT NULL'
                      ORDER BY k.ORDINAL_POSITION SEPARATOR ' AND '),
         ' AND p.`', SUBSTRING_INDEX(GROUP_CONCAT(k.REFERENCED_COLUMN_NAME ORDER BY k.ORDINAL_POSITION), ',', 1),
         '` IS NULL;') AS check_sql
FROM information_schema.KEY_COLUMN_USAGE k
WHERE @mode = 'check'
  AND k.REFERENCED_TABLE_NAME IS NOT NULL
  AND (k.CONSTRAINT_SCHEMA = @db OR k.REFERENCED_TABLE_SCHEMA = @db)
GROUP BY k.CONSTRAINT_SCHEMA, k.TABLE_NAME, k.CONSTRAINT_NAME,
         k.REFERENCED_TABLE_SCHEMA, k.REFERENCED_TABLE_NAME
ORDER BY k.CONSTRAINT_SCHEMA, k.TABLE_NAME, k.CONSTRAINT_NAME;
