SET lock_timeout = '5s';
/*
-- squawk-ignore yetki-degisikligi -- rapor rolü elle açıldı, yalnız okur
*/
GRANT SELECT ON users TO rapor;
RESET lock_timeout;
