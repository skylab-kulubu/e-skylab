SET lock_timeout = '5s';
ALTER TABLE users ADD COLUMN c5 TEXT;
RESET lock_timeout;
