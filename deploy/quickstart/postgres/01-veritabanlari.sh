#!/bin/bash
# Tek Postgres, uygulama başına ayrı veritabanı ve sahibi (ADR 0002). Yalnız ilk açılışta,
# veri dizini boşken çalışır (postgres imajının docker-entrypoint-initdb.d kuralı).
# Parolalar compose'un bu konteynere verdiği QS_*_DB_PASSWORD değişkenlerinden gelir.
set -euo pipefail

psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname postgres \
  -v keycloak_pw="$QS_KEYCLOAK_DB_PASSWORD" \
  -v core_pw="$QS_CORE_DB_PASSWORD" \
  -v account_center_pw="$QS_ACCOUNT_CENTER_DB_PASSWORD" \
  -v skynotify_pw="$QS_SKYNOTIFY_DB_PASSWORD" \
  -v skymail_pw="$QS_SKYMAIL_DB_PASSWORD" \
  -v inscribed_pw="$QS_INSCRIBED_DB_PASSWORD" <<'EOSQL'
SELECT format('CREATE ROLE %I LOGIN PASSWORD %L', 'keycloak', :'keycloak_pw')
WHERE NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'keycloak')\gexec
SELECT format('CREATE ROLE %I LOGIN PASSWORD %L', 'super_skylab', :'core_pw')
WHERE NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'super_skylab')\gexec
SELECT format('CREATE ROLE %I LOGIN PASSWORD %L', 'account_center', :'account_center_pw')
WHERE NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'account_center')\gexec
SELECT format('CREATE ROLE %I LOGIN PASSWORD %L', 'skynotify', :'skynotify_pw')
WHERE NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'skynotify')\gexec
SELECT format('CREATE ROLE %I LOGIN PASSWORD %L', 'skymail', :'skymail_pw')
WHERE NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'skymail')\gexec
SELECT format('CREATE ROLE %I LOGIN PASSWORD %L', 'inscribed', :'inscribed_pw')
WHERE NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'inscribed')\gexec

SELECT format('CREATE DATABASE %I OWNER %I', 'keycloak', 'keycloak')
WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = 'keycloak')\gexec
SELECT format('CREATE DATABASE %I OWNER %I', 'super_skylab', 'super_skylab')
WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = 'super_skylab')\gexec
SELECT format('CREATE DATABASE %I OWNER %I', 'account_center', 'account_center')
WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = 'account_center')\gexec
SELECT format('CREATE DATABASE %I OWNER %I', 'skynotify', 'skynotify')
WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = 'skynotify')\gexec
SELECT format('CREATE DATABASE %I OWNER %I', 'skymail', 'skymail')
WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = 'skymail')\gexec
SELECT format('CREATE DATABASE %I OWNER %I', 'inscribed', 'inscribed')
WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = 'inscribed')\gexec
EOSQL
