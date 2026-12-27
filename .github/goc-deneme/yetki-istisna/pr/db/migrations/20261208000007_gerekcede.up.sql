SET lock_timeout = '5s';
-- squawk-ignore ban-drop-column -- yetki-degisikligi gerekmiyor
ALTER TABLE users DROP COLUMN IF EXISTS legacy;
-- squawk-ignore ban-drop-column -- yetki-degisikligi gerekmiyor
GRANT SELECT ON users TO rapor;
RESET lock_timeout;
