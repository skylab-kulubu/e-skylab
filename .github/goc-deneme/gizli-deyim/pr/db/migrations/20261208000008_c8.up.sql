-- kilit: users
SET lock_timeout = '5s';
ALTER TABLE users ADD COLUMN c8 TEXT;
DO $$
BEGIN
-- kilit: notes
  PERFORM 1;
END $$;
DO $govde$
-- kilit: bozuk; ad
BEGIN END $govde$;
SELECT 'a
-- kilit: dize', E'\'
-- kilit: kacisli', 1 AS "ad
-- kilit: tirnakli";
RESET lock_timeout;
