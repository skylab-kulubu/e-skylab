SET lock_timeout = '5s';
-- squawk-ignore-file prefer-text-field -- bak: yetki-degisikligi kuralı
GRANT SELECT ON users TO rapor;
RESET lock_timeout;
