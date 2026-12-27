SET lock_timeout = '5s';
ALTER TABLE users ADD COLUMN baskasi TEXT;
RESET lock_timeout;
