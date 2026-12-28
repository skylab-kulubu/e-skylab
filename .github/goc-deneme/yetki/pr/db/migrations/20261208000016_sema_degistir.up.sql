SET lock_timeout = '5s';
DROP SCHEMA IF EXISTS eski;
ALTER TABLE users SET SCHEMA arsiv;
RESET lock_timeout;
