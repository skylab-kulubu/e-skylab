SELECT CASE WHEN EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'account_notices' AND column_name = 'read_at'
) THEN 1 ELSE 0 END;
