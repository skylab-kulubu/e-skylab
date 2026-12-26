# Gizlenen DROP TABLE Postgres'in gördüğü gibi görülür: satır sonu \r, iç içe yorum, $a$ metni, E'\'' kaçışı,
# dizedeki "--". Yorumda, dizede ya da $a$ metninde duran DROP TABLE deyim değildir. Kapanmayan yorum kırmızı.
# Blok yorumdaki kilit başlığı sayılmaz.
def kurallar: [.lint.ihlaller[].kural];
.sonuc == "kaldi"
and all(.goc_listesi[0:5][]; kurallar == ["ban-drop-table"] and .lint.ihlaller[0].satir >= 2)
and (.goc_listesi[0].lint.ihlaller[0].satir == 3)
and (.goc_listesi[5].lint.sonuc == "gecti")
and (.goc_listesi[6] | kurallar | index("ayristirma") != null)
and (.goc_listesi[7] | .lint.sonuc == "gecti" and .kilit == ["users"])
