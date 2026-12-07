-- 20261207120000 uygulandı mı: users.nickname var mı (salt okur, tek satır 0/1).
SELECT CASE WHEN EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'users' AND column_name = 'nickname'
) THEN 1 ELSE 0 END;
