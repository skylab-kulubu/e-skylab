SET lock_timeout = '5s';
ALTER TABLE users DROP COLUMN IF EXISTS yok;
RESET lock_timeout;
