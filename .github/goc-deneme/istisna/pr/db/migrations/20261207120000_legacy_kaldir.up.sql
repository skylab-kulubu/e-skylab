SET lock_timeout = '5s';
-- squawk-ignore ban-drop-column -- production'daki sürüm bu sütunu bir yayındır okumuyor
ALTER TABLE users DROP COLUMN IF EXISTS legacy;
RESET lock_timeout;
