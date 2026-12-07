# Bozuk kilit başlığı ve bozuk doğrulama dosyaları kırmızı.
.sonuc == "kaldi"
and all(.goc_listesi[]; .kilit_hatasi != null and .dogrulama.sonuc == "kaldi")
and (.goc_listesi[0].dogrulama.hata | test("birden çok deyim"))
and (.goc_listesi[1].dogrulama.hata | test("salt okur değil"))
and (.goc_listesi[2].dogrulama.hata | test("biçim"))
