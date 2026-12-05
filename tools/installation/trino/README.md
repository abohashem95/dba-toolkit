# 🔺 Trino in Docker with a MongoDB catalog

Run a single-node Trino container, connect it to a MongoDB replica set and expose it to Apache Superset.

![Trino](https://img.shields.io/badge/Trino-Docker-DD00A1?style=flat-square&logo=trino&logoColor=white)
![MongoDB](https://img.shields.io/badge/MongoDB-connector-47A248?style=flat-square&logo=mongodb&logoColor=white)

## 🧩 Prerequisites

- Docker Engine on a RHEL-family server
- A dedicated MongoDB user with the `read` role on `<DB_NAME>`, plus `readWrite` on the `_schema` collection if Trino should maintain it

> ⚠️ A default Trino container has no authentication. The commands below publish the port on 127.0.0.1 only. Configure TLS and authentication before opening it to a network.

## 🗂️ 1. MongoDB catalog file

Keep the connection string out of the catalog file: Trino resolves `${ENV:...}` references from the container environment.

```bash
mkdir -p <TRINO_HOME>/catalog

cat > <TRINO_HOME>/catalog/mongo.properties <<'PROPS'
connector.name=mongodb
mongodb.connection-url=${ENV:MONGO_URL}
mongodb.case-insensitive-name-matching=true
PROPS
```

Create `<TRINO_HOME>/trino.env`, owned by root with mode `600`, containing one line:

```text
MONGO_URL=mongodb://<MONGO_USER>:<URL_ENCODED_PASSWORD>@<MONGO_HOST_1>:27017,<MONGO_HOST_2>:27017/?replicaSet=<REPLICA_SET>&authSource=admin
```

## 🚀 2. Start the container

```bash
docker run -d --name trino \
  --restart always \
  -p 127.0.0.1:8081:8080 \
  --env-file <TRINO_HOME>/trino.env \
  -v <TRINO_HOME>/catalog:/etc/trino/catalog \
  trinodb/trino:<TRINO_VERSION>
```

> 💡 Pin an explicit image tag. Mounting your own catalog directory replaces the sample catalogs shipped in the image.

## ✅ 3. Verify

```bash
docker logs --tail 100 trino
docker exec -it trino trino --server http://localhost:8080
```

```sql
SHOW CATALOGS;
SHOW SCHEMAS FROM mongo;
SHOW TABLES FROM mongo.<DB_NAME>;
```

## 📦 4. Offline install (server without internet access)

```bash
# on a machine with internet access
docker pull trinodb/trino:<TRINO_VERSION>
docker save trinodb/trino:<TRINO_VERSION> -o trino.tar

# copy trino.tar to the target server, then
docker load -i trino.tar
```

## 🔌 5. Connect Apache Superset

Install the `trino` Python package in the Superset environment and add this SQLAlchemy URI:

```text
trino://superset@<TRINO_HOST>:8081/mongo
```

If Superset runs on another host or in another container, a port published on 127.0.0.1 is not reachable from it. Put both containers on a private Docker network, or secure Trino first and then publish the port.

## 🚑 6. Hidden `_id` or unwanted column types

The connector stores the table definitions it guesses from sampled documents in the `_schema` collection. To expose `_id` and show ObjectId columns as text, use [mongodb_schema_fix.js](../../troubleshooting/trino/mongodb_schema_fix.js).

⬅️ [Back to Data platform tools](../../README.md)
