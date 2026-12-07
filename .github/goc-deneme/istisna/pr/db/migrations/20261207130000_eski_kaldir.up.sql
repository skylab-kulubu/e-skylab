SET lock_timeout = '5s';
-- squawk-ignore ban-drop-column
ALTER TABLE users DROP COLUMN IF EXISTS eski;
RESET lock_timeout;
