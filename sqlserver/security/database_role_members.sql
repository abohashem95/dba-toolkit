/*
 * database_role_members.sql
 *
 * Purpose : List database users with their login, type and database roles, to review who has what in a database.
 * Tested  : Written for SQL Server 2012 and later
 * Changes : None. Read-only. Password hashes are deliberately not selected.
 * Usage   : Run in the target database. Users without a role are listed too.
 *
 * Author  : Mohamed Abouhashem
 */

SET NOCOUNT ON;

SELECT DB_NAME()                    AS database_name,
       dp.name                      AS database_user,
       CASE dp.type WHEN 'S' THEN 'SQL user'
                    WHEN 'U' THEN 'Windows user'
                    WHEN 'G' THEN 'Windows group'
                    WHEN 'E' THEN 'External user'
                    WHEN 'X' THEN 'External group' END AS user_type,
       sp.name                      AS login_name,      -- NULL for contained users or orphaned users
       CASE WHEN sp.sid IS NULL AND dp.authentication_type_desc = 'INSTANCE' THEN 'ORPHANED' END AS orphan_flag,
       sp.is_disabled               AS login_disabled,
       r.name                       AS database_role
FROM sys.database_principals AS dp
LEFT JOIN sys.server_principals AS sp
       ON sp.sid = dp.sid
LEFT JOIN sys.database_role_members AS drm
       ON drm.member_principal_id = dp.principal_id
LEFT JOIN sys.database_principals AS r
       ON r.principal_id = drm.role_principal_id
WHERE dp.type IN ('S', 'U', 'G', 'E', 'X')
  AND dp.name NOT IN ('dbo', 'guest', 'INFORMATION_SCHEMA', 'sys')
ORDER BY dp.name, r.name;
