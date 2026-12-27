SELECT CASE WHEN to_regclass('public.news_media_removals') IS NOT NULL
  AND to_regclass('public.news_media_removals_media_idx') IS NOT NULL
  AND EXISTS (SELECT 1 FROM pg_catalog.pg_trigger WHERE tgname = 'news_media_removals_unlink')
THEN 1 ELSE 0 END;
