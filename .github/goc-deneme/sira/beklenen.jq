# Production'ın son göçünden eski sürüm, tanınmayan .sql ve eşi olmayan geri göç kırmızı.
.sonuc == "kaldi"
and .sira.sonuc == "kaldi"
and any(.sira.hatalar[]; .dosya == "db/migrations/20261206000000_geride.up.sql" and (.neden | test("büyük değil")))
and any(.sira.hatalar[]; .dosya == "db/migrations/notlar.sql" and (.neden | test("tanınmayan")))
and any(.sira.hatalar[]; .dosya == "db/migrations/20261208000000_yetim.down.sql" and (.neden | test("eşi olan ileri göç yok")))
and any(.sira.hatalar[]; .dosya == "db/migrations/20261209000000.verify.sql" and (.neden | test("eşi olan ileri göç yok")))
