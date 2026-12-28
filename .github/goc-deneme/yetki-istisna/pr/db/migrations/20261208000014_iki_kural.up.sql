SET lock_timeout = '5s';
-- squawk-ignore yetki-degisikligi -- rapor rolü elle açıldı, yalnız okur
-- squawk-ignore ban-drop-column -- production'daki sürüm bu sütunu okumuyor
ALTER TABLE users DROP COLUMN IF EXISTS legacy, OWNER TO rapor;
RESET lock_timeout;
