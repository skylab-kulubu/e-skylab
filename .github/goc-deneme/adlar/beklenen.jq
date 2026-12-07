# Boşluklu ya da Türkçe harfli ad ve göç biçimine uymayan her dosya tanınmayan: kırmızı.
.sonuc == "kaldi"
and ([.sira.hatalar[] | select(.neden | test("tanınmayan")) | .dosya] | sort)
    == ["db/migrations/20261208000000_kullanıcı_notu.up.sql", "db/migrations/20261208010000_drop users.up.sql", "db/migrations/notlar.txt"]
