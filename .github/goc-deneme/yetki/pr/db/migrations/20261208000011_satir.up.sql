SET lock_timeout = '5s';
ALTER TABLE users ENABLE ROW LEVEL SECURITY;
RESET lock_timeout;
