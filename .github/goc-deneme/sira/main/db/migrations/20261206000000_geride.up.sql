SET lock_timeout = '5s';
ALTER TABLE users ADD COLUMN geride TEXT;
RESET lock_timeout;
