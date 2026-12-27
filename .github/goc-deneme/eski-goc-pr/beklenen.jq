# PR'da yalnız PR'ın değiştirdiği göçün lint'i kırmızı sayılır; main'deki eski göçün hatası raporda görünür.
.sonuc == "gecti"
and .goc_listesi[0].surum == "20261208000000" and .goc_listesi[0].lint.sonuc == "kaldi" and (.goc_listesi[0].pr_degisti | not)
and .goc_listesi[0].dogrulama == null and .goc_listesi[0].dogrulama_hatasi == null
and .goc_listesi[1].surum == "20261208010000" and .goc_listesi[1].lint.sonuc == "gecti" and .goc_listesi[1].pr_degisti
