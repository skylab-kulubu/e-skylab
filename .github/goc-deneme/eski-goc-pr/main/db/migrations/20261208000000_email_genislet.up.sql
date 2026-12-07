-- lock_timeout yok: sütun türü değişimi tabloyu yeniden yazar, dizin yazmaları durdurur.
ALTER TABLE users ALTER COLUMN email TYPE VARCHAR(320);
CREATE INDEX users_email_idx ON users (email);
