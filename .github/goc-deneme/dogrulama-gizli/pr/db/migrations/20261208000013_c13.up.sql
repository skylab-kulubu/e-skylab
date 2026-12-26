SET lock_timeout = '5s';
ALTER TABLE users ADD COLUMN c13 TEXT;
RESET lock_timeout;
