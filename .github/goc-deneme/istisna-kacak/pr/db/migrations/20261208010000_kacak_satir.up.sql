SET lock_timeout = '5s';
-- squawk-ignore --x -- gerekçe gerekçe gerekçe
ALTER TABLE users DROP COLUMN IF EXISTS x;
RESET lock_timeout;
