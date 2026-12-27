# Yetki kuralının istisnası: gerekçeli yorum yalnız altındaki deyimi, -file biçimi bütün dosyayı açar. Gerekçesiz yorum ve
# dizede duran yorum açmaz. squawk'ın kuralıyla aynı yorumda yazılamaz (squawk adı tanımaz, kırmızı olur).
def y: [.lint.ihlaller[] | select(.kural == "yetki-degisikligi") | .satir];
[.goc_listesi[] | y] == [[], [4], [], [], [5], [], []]
and [.goc_listesi[] | .lint.sonuc] == ["gecti", "kaldi", "kaldi", "gecti", "kaldi", "gecti", "kaldi"]
and .goc_listesi[0].lint.istisnalar == [{satir: 2, tur: "squawk-ignore", kurallar: ["yetki-degisikligi"], gerekce: "rapor rolü elle açıldı, yalnız okur"}]
and (.goc_listesi[2].lint.istisna_hatalari | length) == 1
