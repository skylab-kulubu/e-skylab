# main'e birleşmiş göç dosyasını değiştiren PR kırmızı (production'da olmasa da).
.sonuc == "kaldi"
and .degismezlik.sonuc == "kaldi"
and any(.degismezlik.hatalar[]; .dosya == "db/migrations/20261207120000_nickname.up.sql" and (.neden | test("birleşmiş göç dosyası değişmiş")))
