SET LOCAL lock_timeout = '5s';

-- "Görseli kaldır" (docs/news-workflow.md "Media", spec §10.6, ticket 11):
-- YK takes a Media off a News at once, without approval: from every
-- version, from inscribed, and the Media goes within seven days.
--
-- A submitted version's content stays frozen (news_versions_frozen), so a
-- removal is a row of its own: the News, the Media, the addresses the body
-- showed it at, who, why, when. core reads every version of the News
-- without the removed Media (its cover, gallery photo, body image, share
-- image or attachment left out, the body's img at those addresses taken
-- out of what readers get), the publisher writes the live record again
-- without it, and the database keeps it unlinked:
--
--   * a removal deletes the News's news_version_media rows of the Media,
--     which detaches it (sync_news_media_attachments): a News Media no
--     version links is purged 7 days later (20261203183000);
--   * sync_news_version_media never links a removed Media again, whatever
--     a version names.
--
-- The release before neither reads nor writes the table: no row is written
-- here and no link changes.
CREATE TABLE IF NOT EXISTS news_media_removals (
    news_id    UUID        NOT NULL REFERENCES news (id) ON DELETE CASCADE,
    media_id   UUID        NOT NULL REFERENCES media (id),
    -- The addresses the body showed the image at (its page address when
    -- it was removed): the body's img with one of them is left out.
    addresses  TEXT[]      NOT NULL DEFAULT '{}',
    removed_by UUID,
    reason     TEXT,
    removed_at TIMESTAMPTZ NOT NULL,
    PRIMARY KEY (news_id, media_id),
    CONSTRAINT news_media_removals_addresses_check CHECK (cardinality(addresses) <= 4),
    CONSTRAINT news_media_removals_reason_check CHECK (reason IS NULL OR char_length(reason) <= 2000)
);
COMMENT ON TABLE news_media_removals IS
    'A Media YK took off a News (docs/news-workflow.md "Media", "Görseli kaldır"): every version of the News is read without it, it is never linked again, and it is purged 7 days after it was detached. Account erasure drops removed_by and reason (ticket 18).';
CREATE INDEX IF NOT EXISTS news_media_removals_media_idx ON news_media_removals (media_id);

-- 20261203183000's function, a removed Media left out: rows the version no
-- longer names, or names but the News removed, go; the others come.
CREATE OR REPLACE FUNCTION sync_news_version_media()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    DELETE FROM news_version_media held
    WHERE held.version_id = NEW.id
      AND (NOT EXISTS (
            SELECT 1 FROM news_version_media_of(NEW.cover, NEW.gallery, NEW.attachments, NEW.seo, NEW.body_images) named
            WHERE named.media_id = held.media_id AND named.role = held.role
          )
          OR EXISTS (
            SELECT 1 FROM news_media_removals r WHERE r.news_id = NEW.news_id AND r.media_id = held.media_id
          ));
    INSERT INTO news_version_media (version_id, media_id, role, position)
    SELECT NEW.id, named.media_id, named.role, named.position
    FROM news_version_media_of(NEW.cover, NEW.gallery, NEW.attachments, NEW.seo, NEW.body_images) named
    WHERE NOT EXISTS (
        SELECT 1 FROM news_media_removals r WHERE r.news_id = NEW.news_id AND r.media_id = named.media_id
    )
    ON CONFLICT (version_id, media_id, role) DO UPDATE SET position = EXCLUDED.position
    WHERE news_version_media.position IS DISTINCT FROM EXCLUDED.position;
    RETURN NULL;
END;
$$;

-- A removal unlinks the Media from every version of its News, in the
-- statement that writes it: the link rows' trigger deletes their Media
-- attachments, and the Media detaches.
CREATE OR REPLACE FUNCTION news_media_removal_unlink()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    DELETE FROM news_version_media m
    USING news_versions v
    WHERE v.id = m.version_id AND v.news_id = NEW.news_id AND m.media_id = NEW.media_id;
    RETURN NULL;
END;
$$;

DROP TRIGGER IF EXISTS news_media_removals_unlink ON news_media_removals;
CREATE TRIGGER news_media_removals_unlink
    AFTER INSERT ON news_media_removals
    FOR EACH ROW EXECUTE FUNCTION news_media_removal_unlink();
