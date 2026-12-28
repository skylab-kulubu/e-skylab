SET lock_timeout = '5s';
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT SELECT ON TABLES TO rapor;
RESET lock_timeout;
