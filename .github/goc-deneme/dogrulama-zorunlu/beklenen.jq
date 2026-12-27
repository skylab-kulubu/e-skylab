# PR'ın eklediği göçün doğrulama dosyası yoksa kırmızı; main'deki eski göçten istenmez.
.sonuc == "kaldi" and .degismezlik.sonuc == "gecti" and .sira.sonuc == "gecti"
and (.goc_listesi | map(.lint.sonuc)) == ["gecti", "gecti", "gecti"]
and (.goc_listesi | map(.dogrulama.sonuc)) == [null, null, "gecti"]
and (.goc_listesi | map(.dogrulama_hatasi != null)) == [false, true, false]
and (.goc_listesi[1].dogrulama_hatasi | test("db/migrations/20261208000000.verify.sql"))
