SET lock_timeout = '5s';
SELECT $a$ ' $a$;
DROP TABLE notes;
SELECT $a$ ' $a$;
ALTER TABLE users ADD COLUMN c2 TEXT;
RESET lock_timeout;
