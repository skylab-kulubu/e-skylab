SET lock_timeout = '5s';
ALTER TABLE users DROP COLUMN IF EXISTS nickname;
RESET lock_timeout;
