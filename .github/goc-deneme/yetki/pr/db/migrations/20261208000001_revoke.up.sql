SET lock_timeout = '5s';
REVOKE ALL ON users FROM PUBLIC;
RESET lock_timeout;
