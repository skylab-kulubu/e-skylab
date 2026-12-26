SET lock_timeout = '5s';
ALTER TABLE users ADD COLUMN c11 TEXT;
RESET lock_timeout;
