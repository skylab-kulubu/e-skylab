SELECT CASE WHEN (SELECT count(*) FROM pg_stat_activity WHERE pg_terminate_backend(pid)) > 0 THEN 1 ELSE 0 END;
