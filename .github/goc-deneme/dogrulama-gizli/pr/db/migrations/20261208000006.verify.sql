-- satır sonu CRLF
/* dış /* iç; */ yorum; */
SELECT CASE WHEN EXISTS (SELECT 1 FROM pg_catalog.pg_class WHERE relname = 'a;--b/*''c') THEN 1 ELSE 0 END;
