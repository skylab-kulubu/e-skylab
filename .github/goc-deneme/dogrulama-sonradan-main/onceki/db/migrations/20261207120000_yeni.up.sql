SET lock_timeout = '5s';
ALTER TABLE users ADD COLUMN yeni TEXT;
RESET lock_timeout;
