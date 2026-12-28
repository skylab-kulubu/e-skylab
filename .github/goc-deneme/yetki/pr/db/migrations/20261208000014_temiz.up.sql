SET lock_timeout = '5s';
-- GRANT SELECT ON users TO rapor;
/* REVOKE ALL ON users FROM rapor; */
INSERT INTO notes (body) VALUES ('a;GRANT SELECT ON users TO rapor;'), (E'\'; SET ROLE rapor; --'), ($a$ CREATE ROLE rapor; $a$);
UPDATE users SET role = 'admin' WHERE "owner to" = 1;
ALTER TABLE users RENAME COLUMN owner TO owner_id;
ALTER TABLE users RENAME owner
  TO owner_id;
INSERT INTO users (id, role) VALUES (1, 'x') ON CONFLICT (id) DO UPDATE SET role = excluded.role;
CREATE FUNCTION calisinca() RETURNS void LANGUAGE plpgsql AS $$ BEGIN GRANT SELECT ON users TO rapor; END $$;
DO $$
BEGIN
  /* GRANT */ UPDATE users SET role = 'uye'; -- SET ROLE rapor
END $$;
RESET lock_timeout;
