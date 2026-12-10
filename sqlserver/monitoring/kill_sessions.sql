/*
 * kill_sessions.sql
 *
 * Purpose : Preview and, only when confirmed, kill user sessions filtered by
 *           database, login, application, host, idle time or open transaction.
 * Tested  : Written for SQL Server 2012 and later
 * Changes : None while @Execute = 0 (default). With @Execute = 1 it kills the
 *           listed sessions and their open transactions roll back.
 * Usage   : Set the filters, run, review the list, then set @Execute = 1.
 *           Needs VIEW SERVER STATE and ALTER ANY CONNECTION.
 *
 * Author  : Mohamed Abouhashem
 */

SET NOCOUNT ON;

-- Filters: NULL means "do not filter". At least one of the first five is
-- required, so an unedited script can never target the whole instance.
DECLARE @Database     sysname       = NULL;   -- N'<DB_NAME>'
DECLARE @Login        sysname       = NULL;   -- N'<LOGIN_NAME>'
DECLARE @Program      nvarchar(128) = NULL;   -- N'<APP_NAME>'
DECLARE @Host         nvarchar(128) = NULL;   -- N'<HOST_NAME>'
DECLARE @IdleMinutes  int           = NULL;   -- sleeping at least this long
DECLARE @OpenTranOnly bit           = 0;      -- 1 = only with an open transaction
DECLARE @Execute      bit           = 0;      -- 1 = really kill

IF @Database IS NULL AND @Login IS NULL AND @Program IS NULL
   AND @Host IS NULL AND @IdleMinutes IS NULL
BEGIN
    RAISERROR(N'Set at least one of @Database, @Login, @Program, @Host or @IdleMinutes.', 16, 1);
    RETURN;
END;

IF @Database IS NOT NULL AND DB_ID(@Database) IS NULL
BEGIN
    RAISERROR(N'Database %s does not exist.', 16, 1, @Database);
    RETURN;
END;

-- 1. Candidates. System sessions and this session are always excluded.
--    The database filter uses the session's current database; a session that
--    reaches the database through three-part names is not listed.
SELECT s.session_id,
       s.login_name,
       s.host_name,
       s.program_name,
       DB_NAME(s.database_id)                                 AS database_name,
       s.status,
       s.open_transaction_count,
       s.last_request_end_time,
       DATEDIFF(MINUTE, s.last_request_end_time, SYSDATETIME()) AS minutes_since_last_request,
       r.command,
       r.wait_type,
       r.blocking_session_id,
       t.text                                                 AS last_sql_text
  INTO #target
  FROM sys.dm_exec_sessions         AS s
  LEFT JOIN sys.dm_exec_requests    AS r ON r.session_id = s.session_id
  LEFT JOIN sys.dm_exec_connections AS c
    ON c.session_id = s.session_id AND c.parent_connection_id IS NULL  -- skip MARS children
 OUTER APPLY sys.dm_exec_sql_text(c.most_recent_sql_handle) AS t
 WHERE s.is_user_process = 1
   AND s.session_id <> @@SPID
   AND (@Database IS NULL OR s.database_id  = DB_ID(@Database))
   AND (@Login    IS NULL OR s.login_name   = @Login)
   AND (@Program  IS NULL OR s.program_name = @Program)
   AND (@Host     IS NULL OR s.host_name    = @Host)
   AND (@IdleMinutes IS NULL
        OR (s.status = N'sleeping'
            AND s.last_request_end_time <= DATEADD(MINUTE, -@IdleMinutes, SYSDATETIME())))
   AND (@OpenTranOnly = 0 OR s.open_transaction_count > 0);

SELECT * FROM #target ORDER BY open_transaction_count DESC, last_request_end_time;

-- 2. Head blockers on the whole instance: they block others but are not
--    blocked themselves. Killing a session in the middle of a chain rarely
--    clears it, so look here first.
SELECT s.session_id AS head_blocker,
       s.login_name,
       s.program_name,
       s.status,
       s.open_transaction_count,
       b.blocked_sessions AS directly_blocked
  FROM (SELECT blocking_session_id AS session_id, COUNT(DISTINCT session_id) AS blocked_sessions
          FROM sys.dm_exec_requests
         WHERE blocking_session_id > 0
           AND blocking_session_id <> session_id
         GROUP BY blocking_session_id) AS b
  JOIN sys.dm_exec_sessions AS s ON s.session_id = b.session_id
 WHERE NOT EXISTS (SELECT 1
                     FROM sys.dm_exec_requests AS r
                    WHERE r.session_id = b.session_id
                      AND r.blocking_session_id > 0
                      AND r.blocking_session_id <> r.session_id)
 ORDER BY b.blocked_sessions DESC;

-- 3. Kill the sessions listed in section 1, one at a time, so that a session
--    which has already disconnected does not stop the rest.
DECLARE @Id int, @Sql nvarchar(50);

DECLARE kill_list CURSOR LOCAL FAST_FORWARD FOR
    SELECT DISTINCT session_id FROM #target;

OPEN kill_list;
FETCH NEXT FROM kill_list INTO @Id;

WHILE @@FETCH_STATUS = 0
BEGIN
    SET @Sql = N'KILL ' + CAST(@Id AS nvarchar(10)) + N';';

    IF @Execute = 1
    BEGIN
        BEGIN TRY
            EXEC sys.sp_executesql @Sql;
            PRINT N'Done    : ' + @Sql;
        END TRY
        BEGIN CATCH
            PRINT N'Failed  : ' + @Sql + N' ' + ERROR_MESSAGE();
        END CATCH;
    END
    ELSE
        PRINT N'Preview : ' + @Sql;

    FETCH NEXT FROM kill_list INTO @Id;
END;

CLOSE kill_list;
DEALLOCATE kill_list;
DROP TABLE #target;

/*
 * A large transaction can take a long time to roll back. Check progress with:
 *     KILL <SESSION_ID> WITH STATUSONLY;
 * Restarting the instance does not skip the rollback; recovery has to finish it.
 */
