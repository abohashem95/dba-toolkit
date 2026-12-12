/*
 * security_audit_overview.sql
 *
 * Purpose : One-pass security overview of a SQL Server instance: logins, server roles, database roles, explicit permissions, CLR assemblies and endpoints.
 * Tested  : Written for SQL Server 2016 and later
 * Changes : None. Read-only.
 * Usage   : Set the database name below, then run in SSMS or sqlcmd. Each section returns its own result set.
 *           Review the output; the script does not decide what is "wrong".
 *
 * Author  : Mohamed Abouhashem
 */

SET NOCOUNT ON;

USE [<DB_NAME>];   -- database whose users and permissions you want to review
GO

/* 1. Server logins: type, state and last password change (SQL logins only) */
SELECT sp.name,
       sp.type_desc,
       sp.is_disabled,
       sp.create_date,
       sp.default_database_name,
       LOGINPROPERTY(sp.name, 'PasswordLastSetTime') AS password_last_set,
       sl.is_policy_checked,
       sl.is_expiration_checked
FROM sys.server_principals AS sp
LEFT JOIN sys.sql_logins   AS sl ON sl.principal_id = sp.principal_id
WHERE sp.type IN ('S', 'U', 'G')
  AND sp.name NOT LIKE '##%'
ORDER BY sp.type_desc, sp.name;

/* 2. Server role membership (sysadmin and friends first) */
SELECT r.name AS server_role,
       m.name AS member_name,
       m.type_desc
FROM sys.server_role_members AS srm
JOIN sys.server_principals   AS r ON r.principal_id = srm.role_principal_id
JOIN sys.server_principals   AS m ON m.principal_id = srm.member_principal_id
ORDER BY CASE r.name WHEN 'sysadmin' THEN 0 WHEN 'securityadmin' THEN 1 ELSE 2 END,
         r.name, m.name;

/* 3. Database role membership in the current database (roles without members included) */
SELECT r.name AS database_role,
       ISNULL(m.name, N'(no members)') AS member_name
FROM sys.database_principals AS r
LEFT JOIN sys.database_role_members AS drm ON drm.role_principal_id = r.principal_id
LEFT JOIN sys.database_principals   AS m   ON m.principal_id = drm.member_principal_id
WHERE r.type = 'R'
ORDER BY r.name, m.name;

/* 4. Explicit permissions granted or denied in the current database */
SELECT dp.name AS grantee,
       p.state_desc,
       p.permission_name,
       p.class_desc,
       OBJECT_SCHEMA_NAME(p.major_id) AS object_schema,
       OBJECT_NAME(p.major_id)        AS object_name
FROM sys.database_permissions AS p
JOIN sys.database_principals  AS dp ON dp.principal_id = p.grantee_principal_id
WHERE dp.name <> N'public'
ORDER BY dp.name, p.class_desc, object_schema, object_name;

/* 5. Anything granted to PUBLIC or to guest beyond the defaults deserves a look */
SELECT dp.name AS grantee,
       p.state_desc,
       p.permission_name,
       p.class_desc,
       OBJECT_SCHEMA_NAME(p.major_id) AS object_schema,
       OBJECT_NAME(p.major_id)        AS object_name
FROM sys.database_permissions AS p
JOIN sys.database_principals  AS dp ON dp.principal_id = p.grantee_principal_id
WHERE dp.name IN (N'public', N'guest')
  AND p.major_id > 0
  AND OBJECTPROPERTY(p.major_id, 'IsMSShipped') = 0
ORDER BY dp.name, object_schema, object_name;

/* 6. Credentials that let the instance reach outside resources */
SELECT credential_id, name, credential_identity, create_date
FROM sys.credentials;

/* 7. User-defined CLR assemblies and their permission set */
SELECT name, permission_set_desc, create_date, is_user_defined
FROM sys.assemblies
WHERE is_user_defined = 1;

/* 8. Endpoints: what the instance listens on, and whether it is started */
SELECT e.name, e.protocol_desc, e.type_desc, e.state_desc, t.port
FROM sys.endpoints     AS e
LEFT JOIN sys.tcp_endpoints AS t ON t.endpoint_id = e.endpoint_id
ORDER BY e.name;

/* 9. Recent error log entries mentioning failed logins.
      sp_readerrorlog is undocumented; parameters are: log number, log type (1 = SQL Server),
      first search string, second search string. */
EXEC sys.sp_readerrorlog 0, 1, N'Login failed';
