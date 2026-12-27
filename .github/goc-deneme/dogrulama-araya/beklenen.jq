# PR açıkken main'e giren başkasının dosyasız göçü bu PR'a yazılmaz; PR'ın kendi göçü yine görülür.
.sonuc == "gecti" and .olay == "pull_request"
and (.goc_listesi | map(.pr_degisti)) == [false, true]
and (.goc_listesi | map(.dogrulama.sonuc)) == [null, "gecti"]
and all(.goc_listesi[]; .dogrulama_hatasi == null)
