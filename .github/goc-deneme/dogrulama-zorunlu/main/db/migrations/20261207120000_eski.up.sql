SET lock_timeout = '5s';
ALTER TABLE users ADD COLUMN eski TEXT;
RESET lock_timeout;
