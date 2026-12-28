# Yetki kuralının istisnası: gerekçeli yorum yalnız altındaki deyimi, -file biçimi bütün dosyayı açar. Gerekçesiz yorum,
# dizede, blok yorumda ya da başka bir deyimin satır sonunda duran yorum ve başka kuralın gerekçesinde geçen ad açmaz.
# squawk'ın kuralıyla aynı yorumda yazılamaz (squawk adı tanımaz, kırmızı olur).
def y: [.lint.ihlaller[] | select(.kural == "yetki-degisikligi") | .satir];
[.goc_listesi[] | y] == [[], [4], [3], [], [5], [], [], [5], [3], [2], [5], [], [], [], []]
and [.goc_listesi[] | .lint.sonuc] == ["gecti", "kaldi", "kaldi", "gecti", "kaldi", "gecti", "kaldi", "kaldi", "kaldi", "kaldi", "kaldi", "kaldi", "kaldi", "gecti", "gecti"]
and .goc_listesi[0].lint.istisnalar == [{satir: 2, tur: "squawk-ignore", kurallar: ["yetki-degisikligi"], gerekce: "rapor rolü elle açıldı, yalnız okur"}]
# Gerekçesiz, satır sonunda duran ve gerekçesi 10 karakterden kısa yorum ayrıca biçim hatasıdır.
and [.goc_listesi[] | .lint.istisna_hatalari | length] == [0, 0, 1, 0, 0, 0, 0, 0, 0, 1, 0, 1, 0, 0, 0]
# Uygulanan her istisna raporda görünür (dizede duran da listelenir, ama açmaz); gerekçede geçen ad görünmez.
and [.goc_listesi[] | [.lint.istisnalar[].kurallar[] | select(. == "yetki-degisikligi")] | length] == [1, 1, 0, 1, 1, 1, 1, 0, 0, 0, 0, 0, 1, 1, 1]
# Dizede duran istisna metni silinmez: aynı satırdaki DROP TABLE'ı squawk görür.
and any(.goc_listesi[12].lint.ihlaller[]; .kural == "ban-drop-table" and .satir == 3)
