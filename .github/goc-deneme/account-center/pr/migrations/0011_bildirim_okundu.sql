-- kilit: account_notices
SET LOCAL lock_timeout = '5s';
ALTER TABLE account_notices ADD COLUMN read_at TIMESTAMPTZ;
