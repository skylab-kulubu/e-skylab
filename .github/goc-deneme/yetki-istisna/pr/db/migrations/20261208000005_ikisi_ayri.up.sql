SET lock_timeout = '5s';
-- squawk-ignore ban-drop-column -- production'daki sürüm bu sütunu okumuyor
ALTER TABLE users DROP COLUMN IF EXISTS legacy;
-- squawk-ignore yetki-degisikligi -- rapor rolü elle açıldı, yalnız okur
GRANT SELECT ON users TO rapor;
RESET lock_timeout;
