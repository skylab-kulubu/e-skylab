# Yetki kuralının istisnası: gerekçeli yorum yalnız altındaki deyimi, -file biçimi bütün dosyayı açar. Gerekçesiz yorum,
# dizede duran yorum ve başka kuralın gerekçesinde geçen ad açmaz. squawk'ın kuralıyla aynı yorumda yazılamaz (squawk adı tanımaz, kırmızı olur).
def y: [.lint.ihlaller[] | select(.kural == "yetki-degisikligi") | .satir];
[.goc_listesi[] | y] == [[], [4], [3], [], [5], [], [], [5], [3]]
and [.goc_listesi[] | .lint.sonuc] == ["gecti", "kaldi", "kaldi", "gecti", "kaldi", "gecti", "kaldi", "kaldi", "kaldi"]
and .goc_listesi[0].lint.istisnalar == [{satir: 2, tur: "squawk-ignore", kurallar: ["yetki-degisikligi"], gerekce: "rapor rolü elle açıldı, yalnız okur"}]
and (.goc_listesi[2].lint.istisna_hatalari | length) == 1
# Uygulanan her istisna raporda görünür (dizede duran da listelenir, ama açmaz); gerekçede geçen ad görünmez.
and [.goc_listesi[] | [.lint.istisnalar[].kurallar[] | select(. == "yetki-degisikligi")] | length] == [1, 1, 0, 1, 1, 1, 1, 0, 0]
