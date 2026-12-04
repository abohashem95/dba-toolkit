/*
 * superset_delete_user_data.sql
 *
 * Purpose : Remove a Superset user's data and hand shared objects over to another user so the user can be deleted.
 * Tested  : Superset 4.x / 5.x, PostgreSQL metadata database
 * Changes : Deletes and updates rows in the Superset metadata database (inside a transaction that ends with ROLLBACK).
 * Usage   : 1) Back up the metadata database first (pg_dump -Fc -d <SUPERSET_DB> -f <BACKUP_FILE>).
 *           2) psql -d <SUPERSET_DB>, set the two ids below, run the script and review the row counts.
 *           3) Replace ROLLBACK with COMMIT only when the counts look right.
 *           Prefer deactivating the user in the Superset UI when you do not need to purge their history.
 *
 * Author  : Mohamed Abouhashem
 */

-- Find the ids
SELECT id, username, active FROM ab_user ORDER BY id;

\set old_user <USER_ID_TO_REMOVE>
\set new_owner <USER_ID_THAT_TAKES_OWNERSHIP>

BEGIN;

-- Personal data of the user: removed
DELETE FROM logs           WHERE user_id = :old_user;
DELETE FROM query          WHERE user_id = :old_user;
DELETE FROM tab_state      WHERE user_id = :old_user;
DELETE FROM saved_query    WHERE user_id = :old_user;
DELETE FROM dashboard_user WHERE user_id = :old_user;

-- Datasets and metrics created by the user: removed
DELETE FROM sql_metrics    WHERE created_by_fk = :old_user;
DELETE FROM tables         WHERE created_by_fk = :old_user;

-- Shared objects: kept, ownership handed over
UPDATE tagged_object SET created_by_fk = :new_owner WHERE created_by_fk = :old_user;
UPDATE tagged_object SET changed_by_fk = :new_owner WHERE changed_by_fk = :old_user;
UPDATE tag           SET created_by_fk = :new_owner WHERE created_by_fk = :old_user;
UPDATE tag           SET changed_by_fk = :new_owner WHERE changed_by_fk = :old_user;
UPDATE dashboards    SET created_by_fk = :new_owner WHERE created_by_fk = :old_user;
UPDATE dashboards    SET changed_by_fk = :new_owner WHERE changed_by_fk = :old_user;
UPDATE dbs           SET created_by_fk = :new_owner WHERE created_by_fk = :old_user;
UPDATE dbs           SET changed_by_fk = :new_owner WHERE changed_by_fk = :old_user;
UPDATE slices        SET changed_by_fk = :new_owner WHERE changed_by_fk = :old_user;
UPDATE key_value     SET created_by_fk = :new_owner WHERE created_by_fk = :old_user;
UPDATE key_value     SET changed_by_fk = :new_owner WHERE changed_by_fk = :old_user;

-- WARNING: the user row itself is deleted last. Uncomment only after reviewing the counts above.
-- DELETE FROM ab_user_role WHERE user_id = :old_user;
-- DELETE FROM ab_user      WHERE id = :old_user;

-- Safe default: nothing is kept. Change to COMMIT once you are sure.
ROLLBACK;
