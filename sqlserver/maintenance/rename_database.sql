/*
 * rename_database.sql
 *
 * Purpose : Rename a SQL Server database safely, with a check for the target name and a rollback of single-user mode.
 * Tested  : Written for SQL Server 2012 and later
 * Changes : Renames the database. Disconnects all sessions (ROLLBACK IMMEDIATE).
 * Usage   : Set @Old and @New, review the output, then run in master.
 *           Logical and physical file names are NOT renamed by this script.
 *           Update jobs, connection strings and backup scripts afterwards.
 *
 * Author  : Mohamed Abouhashem
 */

USE master;
GO
SET NOCOUNT ON;

DECLARE @Old sysname = N'<OLD_DB_NAME>';
DECLARE @New sysname = N'<NEW_DB_NAME>';
DECLARE @Confirm bit = 0;   -- set to 1 to really rename

IF DB_ID(@Old) IS NULL   THROW 50001, 'Source database does not exist.', 1;
IF DB_ID(@New) IS NOT NULL THROW 50002, 'Target name is already in use.', 1;

IF @Confirm = 0
BEGIN
    PRINT 'Dry run. Would rename ' + QUOTENAME(@Old) + ' to ' + QUOTENAME(@New) + '. Set @Confirm = 1 to run.';
    RETURN;
END

DECLARE @sql nvarchar(max);

-- Single-user mode disconnects everyone; ROLLBACK IMMEDIATE rolls back open work.
SET @sql = N'ALTER DATABASE ' + QUOTENAME(@Old) + N' SET SINGLE_USER WITH ROLLBACK IMMEDIATE;';
EXEC (@sql);

BEGIN TRY
    SET @sql = N'ALTER DATABASE ' + QUOTENAME(@Old) + N' MODIFY NAME = ' + QUOTENAME(@New) + N';';
    EXEC (@sql);
    SET @Old = @New;   -- from here on the database has its new name
END TRY
BEGIN CATCH
    PRINT 'Rename failed: ' + ERROR_MESSAGE();
END CATCH

-- Always return to multi-user mode, whether the rename worked or not.
SET @sql = N'ALTER DATABASE ' + QUOTENAME(@Old) + N' SET MULTI_USER;';
EXEC (@sql);

SELECT name, state_desc, user_access_desc FROM sys.databases WHERE name IN (@Old, @New);
