SET lock_timeout = '5s';
ALTER TABLE users
  OWNER TO baska;
RESET lock_timeout;
