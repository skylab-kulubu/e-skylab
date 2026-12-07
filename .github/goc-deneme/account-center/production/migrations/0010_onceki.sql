SET LOCAL lock_timeout = '5s';
ALTER TABLE account_sessions ADD COLUMN IF NOT EXISTS salt TEXT;
