SET lock_timeout = '5s';
-- squawk-ignore yetki-degisikligi -- gerekli
GRANT SELECT ON users TO rapor;
RESET lock_timeout;
