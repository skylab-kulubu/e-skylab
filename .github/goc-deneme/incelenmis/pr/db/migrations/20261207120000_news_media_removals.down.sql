SET LOCAL lock_timeout = '5s';

-- Refuses while a removal is recorded: without the table core would read
-- the removed Media in the versions again and a draft's write would link it
-- back. The release before neither reads nor writes the table, so a code
-- rollback needs no down; run this only to remove an unused feature. The
-- link function is 20261203183000's again.
LOCK TABLE news_media_removals IN ACCESS EXCLUSIVE MODE;

DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM news_media_removals) THEN
        RAISE EXCEPTION 'refusing to drop the News Media removals while they hold rows';
    END IF;
END
$$;

DROP TRIGGER IF EXISTS news_media_removals_unlink ON news_media_removals;
DROP FUNCTION IF EXISTS news_media_removal_unlink();

CREATE OR REPLACE FUNCTION sync_news_version_media()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    DELETE FROM news_version_media held
    WHERE held.version_id = NEW.id
      AND NOT EXISTS (
        SELECT 1 FROM news_version_media_of(NEW.cover, NEW.gallery, NEW.attachments, NEW.seo, NEW.body_images) named
        WHERE named.media_id = held.media_id AND named.role = held.role
      );
    INSERT INTO news_version_media (version_id, media_id, role, position)
    SELECT NEW.id, named.media_id, named.role, named.position
    FROM news_version_media_of(NEW.cover, NEW.gallery, NEW.attachments, NEW.seo, NEW.body_images) named
    ON CONFLICT (version_id, media_id, role) DO UPDATE SET position = EXCLUDED.position
    WHERE news_version_media.position IS DISTINCT FROM EXCLUDED.position;
    RETURN NULL;
END;
$$;

DROP TABLE IF EXISTS news_media_removals;
