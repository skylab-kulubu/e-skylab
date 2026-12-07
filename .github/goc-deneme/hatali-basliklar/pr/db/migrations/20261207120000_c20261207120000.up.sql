-- kilit: users; DROP TABLE x
SET lock_timeout = '5s';
ALTER TABLE users ADD COLUMN c20261207120000 TEXT;
RESET lock_timeout;
