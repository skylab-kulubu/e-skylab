SET lock_timeout = '5s';
/* dış /* iç */ -- */ GRANT SELECT ON users TO rapor;
-- açıklamaREVOKE ALL ON users FROM rapor;
RESET lock_timeout;
