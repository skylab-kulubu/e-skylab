SELECT CASE WHEN pg_get_indexdef('users_pkey'::regclass) IS NOT NULL AND EXISTS (SELECT 1 FROM pg_catalog.pg_class WHERE relname = 'users') THEN 1 ELSE 0 END;
