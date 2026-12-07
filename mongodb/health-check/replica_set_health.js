/*
 * replica_set_health.js
 *
 * Purpose : Show every replica set member with state, health, uptime and replication lag, and flag problems.
 * Tested  : Uses rs.status() fields available in MongoDB 4.4 and later. Run with mongosh.
 * Changes : None. Read-only.
 * Usage   : mongosh "<MONGO_URI>" -u <ADMIN_USER> -p --authenticationDatabase admin --file replica_set_health.js
 *           Optional: --eval "var MAX_LAG_SEC=30" before --file (default 10). Needs the clusterMonitor role.
 *
 * Author  : Mohamed Abouhashem
 */

const maxLag = (typeof MAX_LAG_SEC !== "undefined") ? MAX_LAG_SEC : 10;
const status = rs.status();
const primary = status.members.find(m => m.stateStr === "PRIMARY");
const problems = [];

if (!primary) {
    problems.push("No PRIMARY in the replica set");
}

const rows = status.members.map(m => {
    const arbiter = m.stateStr === "ARBITER";
    // Lag is measured against the primary's last applied operation; arbiters hold no data.
    const lag = (primary && !arbiter && m.health === 1)
        ? Math.max(0, Math.round((primary.optimeDate - m.optimeDate) / 1000))
        : null;

    if (m.health !== 1) {
        problems.push(`${m.name} is unreachable`);
    } else if (!["PRIMARY", "SECONDARY", "ARBITER"].includes(m.stateStr)) {
        problems.push(`${m.name} is in state ${m.stateStr}`);
    }
    if (lag !== null && lag > maxLag) {
        problems.push(`${m.name} lags ${lag} s (limit ${maxLag} s)`);
    }

    return {
        member: m.name,
        state: m.stateStr,
        health: m.health,
        uptimeHours: Math.round((m.uptime || 0) / 360) / 10,
        lagSec: lag === null ? "-" : lag
    };
});

print(`Replica set: ${status.set}`);
console.table(rows);

if (problems.length === 0) {
    print("OK: all members healthy.");
} else {
    print("ATTENTION:");
    problems.forEach(p => print(` - ${p}`));
    process.exitCode = 1;   // lets a wrapper script or monitoring job detect the failure
}
