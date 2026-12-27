SET lock_timeout = '5s';
ALTER TABLE users ADD COLUMN dosyasiz TEXT;
RESET lock_timeout;
