# main'e itişte de yalnız bu itişin eklediği göçten doğrulama dosyası istenir.
.sonuc == "kaldi" and .olay == "push"
and (.goc_listesi | map(.dogrulama)) == [null, null]
and (.goc_listesi | map(.dogrulama_hatasi != null)) == [false, true]
