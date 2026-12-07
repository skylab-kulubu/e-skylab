# Kural adı yerine "--" yazan istisna yorumu (squawk'ta bütün kuralları kapatır) kırmızı.
.sonuc == "kaldi"
and all(.goc_listesi[]; .lint.sonuc == "kaldi" and (.lint.istisna_hatalari | length) == 1 and (.lint.istisnalar | length) == 0)
