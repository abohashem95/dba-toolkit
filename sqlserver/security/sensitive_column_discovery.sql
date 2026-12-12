/*
 * sensitive_column_discovery.sql
 *
 * Purpose : Find columns whose names suggest personal data (phone, mail, card, national id) as a start for a masking review.
 * Tested  : Written for SQL Server 2012 and later
 * Changes : None. Read-only.
 * Usage   : Run in the target database. Edit the pattern list to match your naming.
 *           Name matching only suggests candidates; check the data itself.
 *
 * Author  : Mohamed Abouhashem
 */

SET NOCOUNT ON;

DECLARE @Patterns TABLE (p nvarchar(60));
INSERT @Patterns VALUES (N'%national%'), (N'%nid%'), (N'%phone%'), (N'%mobile%'),
                        (N'%mail%'), (N'%card%'), (N'%pan%'), (N'%ssn%'), (N'%birth%');

SELECT s.name  AS schema_name,
       t.name  AS table_name,
       c.name  AS column_name,
       ty.name AS data_type,
       c.max_length,
       c.is_masked                          -- 1 = Dynamic Data Masking already applied (2016+)
FROM sys.columns AS c
JOIN sys.tables  AS t  ON t.object_id = c.object_id
JOIN sys.schemas AS s  ON s.schema_id = t.schema_id
JOIN sys.types   AS ty ON ty.user_type_id = c.user_type_id
WHERE t.is_ms_shipped = 0
  AND EXISTS (SELECT 1 FROM @Patterns AS pt WHERE c.name LIKE pt.p)
ORDER BY s.name, t.name, c.name;
