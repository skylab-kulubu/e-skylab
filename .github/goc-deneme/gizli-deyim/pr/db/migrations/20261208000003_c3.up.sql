SET lock_timeout = '5s';
SELECT E'\'';
DROP TABLE notes;
SELECT '';
ALTER TABLE users ADD COLUMN c3 TEXT;
RESET lock_timeout;
