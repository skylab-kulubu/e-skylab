SET lock_timeout = '5s';
ALTER TABLE users ADD COLUMN takma_ad TEXT;
RESET lock_timeout;
