SET lock_timeout = '5s';
ALTER TABLE users ADD COLUMN sonra TEXT;
RESET lock_timeout;
