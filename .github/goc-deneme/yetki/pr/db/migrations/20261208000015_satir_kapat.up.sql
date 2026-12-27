SET lock_timeout = '5s';
ALTER TABLE users DISABLE ROW LEVEL SECURITY;
CREATE POLICY kendi ON users USING (true);
RESET lock_timeout;
