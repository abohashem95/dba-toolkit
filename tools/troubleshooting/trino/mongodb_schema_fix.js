/*
 * mongodb_schema_fix.js
 *
 * Purpose : Fix the Trino MongoDB connector's _schema collection so _id is visible and ObjectId columns are exposed as varchar.
 * Tested  : Based on notes for the Trino MongoDB connector (Trino 390). Verify on your version in a test environment first.
 * Changes : Report only by default. With APPLY=true it UPDATES documents in the _schema collection (backup copy taken first).
 * Usage   : mongosh "<MONGO_URI_WITH_DB>" --file mongodb_schema_fix.js
 *           mongosh "<MONGO_URI_WITH_DB>" --eval "var APPLY=true" --file mongodb_schema_fix.js
 *           Leave the password out of the URI so mongosh prompts for it.
 *
 * Author  : Mohamed Abouhashem
 */

const apply = (typeof APPLY !== "undefined") && APPLY === true;
const schema = db.getCollection("_schema");

const objectIdFilter = { "fields.type": { $in: ["ObjectId", "array(ObjectId)"] } };
const hiddenIdFilter = { fields: { $elemMatch: { name: "_id", hidden: true } } };

print("Tables with ObjectId columns:");
schema.find(objectIdFilter, { _id: 0, table: 1 }).forEach(d => print("  " + d.table));
print("Tables with a hidden _id column:");
schema.find(hiddenIdFilter, { _id: 0, table: 1 }).forEach(d => print("  " + d.table));

if (!apply) {
    print("Report only. Re-run with --eval \"var APPLY=true\" to change _schema.");
} else {
    // Keep a copy: _schema may contain hand-made edits that cannot be re-guessed.
    const backupName = "_schema_backup_" + new Date().toISOString().replace(/\D/g, "").slice(0, 14);
    schema.aggregate([{ $match: {} }, { $out: backupName }]).toArray();
    print("Backup collection: " + backupName);

    // Scalar and array types are updated separately so that arrays stay arrays.
    [["ObjectId", "varchar"], ["array(ObjectId)", "array(varchar)"]].forEach(([from, to]) => {
        const r = schema.updateMany(
            { "fields.type": from },
            { $set: { "fields.$[f].type": to } },
            { arrayFilters: [{ "f.type": from }] }
        );
        print(from + " -> " + to + ": " + r.modifiedCount + " table(s)");
    });

    const r = schema.updateMany(
        hiddenIdFilter,
        { $set: { "fields.$[f].hidden": false } },
        { arrayFilters: [{ "f.name": "_id", "f.hidden": true }] }
    );
    print("_id made visible: " + r.modifiedCount + " table(s)");
    print("Restart Trino (or wait for its metadata cache to expire), then check with DESCRIBE.");
}

// To make the connector guess one table again, delete only that table's entry.
// WARNING: manual changes to that entry are lost.
// db.getCollection("_schema").deleteOne({ table: "<TABLE_NAME>" });
