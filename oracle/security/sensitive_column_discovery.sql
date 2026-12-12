/*
 * sensitive_column_discovery.sql
 *
 * Purpose : Find columns whose names suggest personal data (phone, mail, card, national id) in a schema as a start for a masking review.
 * Tested  : Written for Oracle 12c and later
 * Changes : None. Read-only.
 * Usage   : Run in SQL*Plus or SQL Developer. Set the schema in the DEFINE line.
 *           Tables never analyzed have NULL num_rows and are still listed.
 *           Name matching only suggests candidates; check the data itself.
 *
 * Author  : Mohamed Abouhashem
 */

DEFINE schema_name = '<SCHEMA>'

SELECT c.owner,
       c.table_name,
       c.column_name,
       c.data_type,
       c.data_length,
       t.num_rows
FROM   all_tab_columns c
JOIN   all_tables t
       ON t.owner = c.owner AND t.table_name = c.table_name
WHERE  c.owner = UPPER('&schema_name')
AND    NVL(t.num_rows, 1) > 0      -- skip tables known to be empty
AND    REGEXP_LIKE(c.column_name,
         'NATIONAL|NID|PHONE|MOBILE|MAIL|CARD|PAN|SSN|BIRTH', 'i')
ORDER  BY c.table_name, c.column_name;
