# superset_config.py
#
# Purpose : Sample Apache Superset 5 configuration with a PostgreSQL metadata DB, Redis cache and Celery for SQL Lab.
# Tested  : Superset 5.x, Python 3.12, Redis 6+
# Changes : None. Configuration file, copy to <SUPERSET_HOME> and point SUPERSET_CONFIG_PATH to it.
# Usage   : export SUPERSET_SECRET_KEY and SUPERSET_DB_URI first; secrets are never stored in this file.
#
# Author  : Mohamed Abouhashem

import os

from cachelib.redis import RedisCache

# --- Secrets from the environment (the app refuses to start without a real key) ---
SECRET_KEY = os.environ["SUPERSET_SECRET_KEY"]
SQLALCHEMY_DATABASE_URI = os.environ["SUPERSET_DB_URI"]

# --- SQL Lab limits ---
SQL_MAX_ROW = 100000
DISPLAY_MAX_ROW = 1000
DEFAULT_SQLLAB_LIMIT = 1000

# --- Redis ---
REDIS_HOST = os.getenv("REDIS_HOST", "localhost")
REDIS_PORT = os.getenv("REDIS_PORT", "6379")
REDIS_CELERY_DB = os.getenv("REDIS_CELERY_DB", "2")
REDIS_RESULTS_DB = os.getenv("REDIS_RESULTS_DB", "3")
REDIS_CACHE_DB = os.getenv("REDIS_CACHE_DB", "4")

RATELIMIT_STORAGE_URI = f"redis://{REDIS_HOST}:{REDIS_PORT}"

CACHE_CONFIG = {
    "CACHE_TYPE": "RedisCache",
    "CACHE_DEFAULT_TIMEOUT": 900,
    "CACHE_KEY_PREFIX": "superset_results",
    "CACHE_REDIS_URL": f"redis://{REDIS_HOST}:{REDIS_PORT}/{REDIS_CACHE_DB}",
}
DATA_CACHE_CONFIG = CACHE_CONFIG


# --- Celery: run long SQL Lab queries asynchronously ---
class CeleryConfig:
    broker_url = f"redis://{REDIS_HOST}:{REDIS_PORT}/{REDIS_CELERY_DB}"
    imports = ("superset.sql_lab", "superset.tasks.thumbnails")
    result_backend = f"redis://{REDIS_HOST}:{REDIS_PORT}/{REDIS_RESULTS_DB}"
    worker_prefetch_multiplier = 2
    task_time_limit = 3600
    task_soft_time_limit = 3500
    broker_connection_retry_on_startup = True
    broker_transport_options = {
        "visibility_timeout": 3600,  # keep >= task_time_limit
        "retry_policy": {
            "max_retries": 5,
            "interval_start": 0,
            "interval_step": 2,
            "interval_max": 30,
        },
    }


CELERY_CONFIG = CeleryConfig

# Results of async queries are kept in Redis so any web worker can serve them.
RESULTS_BACKEND = RedisCache(
    host=REDIS_HOST, port=int(REDIS_PORT), key_prefix="superset_results"
)

# --- CSV export: UTF-8 with BOM so Excel shows non-Latin text correctly ---
CSV_EXPORT = {"encoding": "utf-8-sig"}
