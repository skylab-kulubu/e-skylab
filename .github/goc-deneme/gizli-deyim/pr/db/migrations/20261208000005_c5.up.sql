SET lock_timeout = '5s';
/* dış /* iç */ DROP TABLE notes; */
SELECT 'DROP TABLE notes;', E'\'; DROP TABLE notes; --', $a$ DROP TABLE notes; $a$;
ALTER TABLE users ADD COLUMN c5 TEXT;
RESET lock_timeout;
