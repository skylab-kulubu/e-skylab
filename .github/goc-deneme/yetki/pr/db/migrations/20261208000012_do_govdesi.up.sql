SET lock_timeout = '5s';
DO $$
BEGIN
  -- GRANT yorumda
  IF true THEN GRANT SELECT ON users TO rapor; END IF;
  EXECUTE 'REVOKE ALL ON users FROM rapor';
  EXECUTE format($q$ALTER TABLE %I OWNER TO rapor$q$, 'users');
END $$;
RESET lock_timeout;
