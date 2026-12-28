SET lock_timeout = '5s';
SELECT set_config('search_path', 'public', true);
SELECT set_config('role', 'rapor', true); -- set_config('role')
RESET lock_timeout;
