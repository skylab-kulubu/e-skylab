SET lock_timeout = '5s';
CREATE FUNCTION sayi() RETURNS int LANGUAGE sql SECURITY DEFINER AS 'SELECT 1';
RESET lock_timeout;
