SET lock_timeout = '5s';
-- squawk-ignore-file yetki-degisikligi -- rapor rolü elle açıldı, yalnız okur
GRANT SELECT ON users TO rapor;
GRANT SELECT ON notes TO rapor;
RESET lock_timeout;
