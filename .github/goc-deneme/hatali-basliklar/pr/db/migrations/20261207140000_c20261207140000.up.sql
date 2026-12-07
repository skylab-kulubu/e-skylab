-- kilit: users; DROP TABLE x
SET lock_timeout = '5s';
ALTER TABLE users ADD COLUMN c20261207140000 TEXT;
RESET lock_timeout;
