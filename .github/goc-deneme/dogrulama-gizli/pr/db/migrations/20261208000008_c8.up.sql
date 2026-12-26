SET lock_timeout = '5s';
ALTER TABLE users ADD COLUMN c8 TEXT;
RESET lock_timeout;
