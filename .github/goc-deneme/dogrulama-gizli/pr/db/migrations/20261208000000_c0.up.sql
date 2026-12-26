SET lock_timeout = '5s';
ALTER TABLE users ADD COLUMN c0 TEXT;
RESET lock_timeout;
