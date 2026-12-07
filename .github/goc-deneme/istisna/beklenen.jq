# Gerekçeli istisna geçer, gerekçesiz istisna kırmızı.
.sonuc == "kaldi"
and (.goc_listesi | length) == 2
and .goc_listesi[0].lint.sonuc == "gecti"
and .goc_listesi[0].lint.istisnalar[0].kurallar == ["ban-drop-column"]
and (.goc_listesi[0].lint.istisnalar[0].gerekce | test("bir yayındır"))
and .goc_listesi[1].lint.sonuc == "kaldi"
and (.goc_listesi[1].lint.istisna_hatalari | length) == 1
and .goc_listesi[1].lint.istisna_hatalari[0].satir == 2
