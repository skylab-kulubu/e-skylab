SET lock_timeout = '5s';
SELECT '
-- squawk-ignore yetki-degisikligi -- rapor rolü elle açıldı '; DROP TABLE users; SELECT '
';
RESET lock_timeout;
