SET lock_timeout = '5s';
SELECT 'a--';
DROP TABLE notes;
ALTER TABLE users ADD COLUMN c4 TEXT;
RESET lock_timeout;
