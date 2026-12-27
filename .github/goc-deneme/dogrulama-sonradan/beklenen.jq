# main'de duran göçe yalnız doğrulama dosyasını eklemek yeşildir ve rapora geçer.
.sonuc == "gecti" and .olay == "pull_request" and (.goc_listesi | length) == 1
and .goc_listesi[0].dogrulama.sonuc == "gecti" and .goc_listesi[0].dogrulama_hatasi == null
