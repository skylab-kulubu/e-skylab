# main'de production'daki göç değişmiş ve biri silinmiş: kırmızı.
.sonuc == "kaldi"
and .olay == "push"
and ([.degismezlik.hatalar[] | select(.dosya == "db/migrations/20261206180000_onceki.up.sql" and (.neden | test("farklı")))] | length) == 1
and ([.degismezlik.hatalar[] | select(.dosya == "db/migrations/20261206180000_onceki.down.sql" and (.neden | test("yok")))] | length) == 1
and any(.degismezlik.hatalar[]; .dosya == "db/migrations/20261206180000_onceki.up.sql" and (.neden | test("birleşmiş göç dosyası değişmiş")))
and any(.degismezlik.hatalar[]; .dosya == "db/migrations/20261206180000_onceki.down.sql" and (.neden | test("birleşmiş göç dosyası silinmiş")))
