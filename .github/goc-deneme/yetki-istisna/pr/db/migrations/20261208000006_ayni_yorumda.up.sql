SET lock_timeout = '5s';
-- squawk-ignore ban-drop-column, yetki-degisikligi -- production'daki sürüm bu sütunu okumuyor
ALTER TABLE users DROP COLUMN IF EXISTS legacy;
RESET lock_timeout;
