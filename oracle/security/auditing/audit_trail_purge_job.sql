/*
 * audit_trail_purge_job.sql
 *
 * Purpose : Creates a scheduled DBMS_AUDIT_MGMT job that purges the standard audit trail (SYS.AUD$) so it does not fill SYSTEM/SYSAUX.
 * Tested  : 19c (syntax per Oracle documentation, run on a test system first)
 * Changes : Creates a purge job. The create and drop blocks are commented out; the job deletes audit rows once it runs.
 * Usage   : sqlplus / as sysdba @audit_trail_purge_job.sql   (review, then uncomment the block you need)
 *
 * Author  : Mohamed Abouhashem
 */
SET LINESIZE 200 PAGESIZE 100 SERVEROUTPUT ON

-- Existing purge jobs
COL job_name FOR A35
SELECT job_name, job_status, audit_trail, job_frequency FROM dba_audit_mgmt_cleanup_jobs;

-- Archive or export what you must keep BEFORE enabling the purge.

-- Step 1. Initialise cleanup (needed once). 720 hours = 30 days between cleanups.
-- BEGIN
--   DBMS_AUDIT_MGMT.INIT_CLEANUP(
--     audit_trail_type         => DBMS_AUDIT_MGMT.AUDIT_TRAIL_AUD_STD,
--     default_cleanup_interval => 720);
-- END;
-- /

-- Step 2. Create the job. With use_last_arch_timestamp => TRUE only rows older
-- than the last archive timestamp are removed, so set that timestamp deliberately:
-- BEGIN
--   DBMS_AUDIT_MGMT.SET_LAST_ARCHIVE_TIMESTAMP(
--     audit_trail_type  => DBMS_AUDIT_MGMT.AUDIT_TRAIL_AUD_STD,
--     last_archive_time => SYSTIMESTAMP - INTERVAL '90' DAY);
--   DBMS_AUDIT_MGMT.CREATE_PURGE_JOB(
--     audit_trail_type           => DBMS_AUDIT_MGMT.AUDIT_TRAIL_AUD_STD,
--     audit_trail_purge_interval => 720,
--     audit_trail_purge_name     => 'STD_AUDIT_TRAIL_PURGE_JOB',
--     use_last_arch_timestamp    => TRUE);
-- END;
-- /
-- Note: the last archive timestamp is not moved forward by the job itself;
-- refresh it from a scheduled task if you want a rolling retention window.

-- Remove the job and the cleanup setup again:
-- BEGIN
--   DBMS_AUDIT_MGMT.DROP_PURGE_JOB(audit_trail_purge_name => 'STD_AUDIT_TRAIL_PURGE_JOB');
--   DBMS_AUDIT_MGMT.DEINIT_CLEANUP(audit_trail_type => DBMS_AUDIT_MGMT.AUDIT_TRAIL_AUD_STD);
-- END;
-- /
