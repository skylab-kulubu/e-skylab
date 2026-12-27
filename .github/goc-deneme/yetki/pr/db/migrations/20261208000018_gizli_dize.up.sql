SET lock_timeout = '5s';
DO $$
BEGIN
  EXECUTE '/* not */ GRANT SELECT ON users TO rapor';
  EXECUTE E'\nREVOKE ALL ON users FROM rapor';
  PERFORM set_config('role', 'rapor', true);
END $$;
RESET lock_timeout;
