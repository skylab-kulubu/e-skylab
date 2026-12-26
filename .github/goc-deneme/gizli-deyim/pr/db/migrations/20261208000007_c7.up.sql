/* eski:
-- kilit: notes
*/
-- kilit: users
SET lock_timeout = '5s';
ALTER TABLE users ADD COLUMN c7 TEXT;
RESET lock_timeout;
