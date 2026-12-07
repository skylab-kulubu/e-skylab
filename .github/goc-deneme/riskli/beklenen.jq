# Bilinen riskli göç kırmızı: lock_timeout yok, sütun türü değişimi, eşzamanlı olmayan dizin.
.sonuc == "kaldi"
and (.goc_listesi[0].lint.sonuc == "kaldi")
and ([.goc_listesi[0].lint.ihlaller[].kural] as $k
     | ($k | index("require-lock-timeout")) != null
       and ($k | index("changing-column-type")) != null
       and ($k | index("require-concurrent-index-creation")) != null)
and .degismezlik.sonuc == "gecti"
