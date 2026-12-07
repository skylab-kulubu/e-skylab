-- kilit: users, public.sessions
SET lock_timeout = '5s';
ALTER TABLE users ADD COLUMN nickname TEXT;
RESET lock_timeout;
