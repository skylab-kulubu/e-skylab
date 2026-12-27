-- 20261207120000 uygulandı mı: users.nickname var mı (salt okur, tek satır 0/1).
SELECT CASE WHEN EXISTS (
    SELECT 1 FROM pg_catalog.pg_attribute
    WHERE attrelid = to_regclass('public.users') AND attname = 'nickname' AND NOT attisdropped
) THEN 1 ELSE 0 END;
