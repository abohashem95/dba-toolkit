/*
 * unified_audit_purge.sql
 *
 * Purpose : Reports unified audit trail size and purge history, with guarded steps to purge records older than a retention period.
 * Tested  : 19c
 * Changes : None as shipped (read-only report). The commented blocks delete audit records and create jobs.
 * Usage   : sqlplus <USER>@<TNS_ALIAS> @unified_audit_purge.sql   (needs AUDIT_ADMIN and SELECT on DBA views)
 *
 * Author  : Mohamed Abouhashem
 */

SET LINESIZE 200 PAGESIZE 100 VERIFY OFF
DEFINE retention_days = 90

PROMPT === Records in the unified audit trail (current container)
SELECT COUNT(*)                 AS records,
       MIN(event_timestamp_utc) AS oldest_utc,
       MAX(event_timestamp_utc) AS newest_utc,
       COUNT(CASE WHEN event_timestamp_utc <
                  SYS_EXTRACT_UTC(SYSTIMESTAMP) - NUMTODSINTERVAL(&retention_days, 'DAY')
                  THEN 1 END)   AS older_than_retention
FROM   unified_audit_trail;

PROMPT === Space used by AUDSYS segments
SELECT tablespace_name,
       segment_type,
       ROUND(SUM(bytes) / 1024 / 1024) AS size_mb
FROM   dba_segments
WHERE  owner = 'AUDSYS'
GROUP  BY tablespace_name, segment_type
ORDER  BY size_mb DESC;

PROMPT === Last archive timestamp and purge jobs
COLUMN audit_trail     FORMAT A24
COLUMN last_archive_ts FORMAT A40
COLUMN job_name        FORMAT A30
COLUMN job_frequency   FORMAT A40
SELECT audit_trail, last_archive_ts
FROM   dba_audit_mgmt_last_arch_ts;

SELECT job_name, job_status, audit_trail, job_frequency
FROM   dba_audit_mgmt_cleanup_jobs;

PROMPT === Recent cleanup runs
SELECT audit_trail, cleanup_time, delete_count, was_forced
FROM   dba_audit_mgmt_clean_events
ORDER  BY cleanup_time DESC
FETCH  FIRST 10 ROWS ONLY;

/*
 * WARNING: purged audit records cannot be recovered. Export or archive them
 * first if your security policy or a regulator requires retention, and get
 * approval before running any block below.
 *
 * Step 1 - mark everything older than the retention period as archived.
 *          The timestamp for the unified trail is given in UTC.
 *
 * BEGIN
 *   DBMS_AUDIT_MGMT.SET_LAST_ARCHIVE_TIMESTAMP(
 *     audit_trail_type  => DBMS_AUDIT_MGMT.AUDIT_TRAIL_UNIFIED,
 *     last_archive_time => SYS_EXTRACT_UTC(SYSTIMESTAMP)
 *                          - NUMTODSINTERVAL(&retention_days, 'DAY'));
 * END;
 * /
 *
 * Step 2 - purge only what is older than that timestamp.
 *          Keep use_last_arch_timestamp TRUE: FALSE deletes everything.
 *
 * BEGIN
 *   DBMS_AUDIT_MGMT.CLEAN_AUDIT_TRAIL(
 *     audit_trail_type        => DBMS_AUDIT_MGMT.AUDIT_TRAIL_UNIFIED,
 *     use_last_arch_timestamp => TRUE);
 * END;
 * /
 *
 * Optional - automate it. The purge job only deletes up to the last archive
 * timestamp, so a second job must keep moving that timestamp forward.
 *
 * BEGIN
 *   DBMS_SCHEDULER.CREATE_JOB(
 *     job_name        => 'UNIFIED_AUDIT_SET_ARCH_TS',
 *     job_type        => 'PLSQL_BLOCK',
 *     job_action      => 'BEGIN DBMS_AUDIT_MGMT.SET_LAST_ARCHIVE_TIMESTAMP(
 *                           DBMS_AUDIT_MGMT.AUDIT_TRAIL_UNIFIED,
 *                           SYS_EXTRACT_UTC(SYSTIMESTAMP)
 *                           - NUMTODSINTERVAL(&retention_days, ''DAY'')); END;',
 *     repeat_interval => 'FREQ=DAILY;BYHOUR=1',
 *     enabled         => TRUE);
 *
 *   DBMS_AUDIT_MGMT.CREATE_PURGE_JOB(
 *     audit_trail_type           => DBMS_AUDIT_MGMT.AUDIT_TRAIL_UNIFIED,
 *     audit_trail_purge_interval => 24,   -- hours
 *     audit_trail_purge_name     => 'UNIFIED_AUDIT_PURGE',
 *     use_last_arch_timestamp    => TRUE);
 * END;
 * /
 */
