# Doğrulama dosyası Postgres'in ayırdığı gibi ayrılır: \r, iç içe yorum ve E'\'' ile gizlenen ikinci deyim kırmızı;
# $a$ metnindeki ve E dizesindeki noktalı virgül deyim ayırmaz (yine de dolar tırnağı ve ters bölü yasak); kapanmayan
# yorum kırmızı. Yayın ajanının reddettiği her dosya burada da kırmızı: blok yorum, satır sonu ve sekme dışında denetim
# karakteri (CRLF de), bozuk UTF-8, 8192 bayttan uzun dosya, eşleşmeyen parantez. Dizedeki ; ve -- geçer.
(.goc_listesi | map(.dogrulama.hata // .dogrulama.sonuc)) as $h
| .sonuc == "kaldi" and ($h | length) == 15
and all($h[0,1,2,8]; test("birden çok deyim"))
and all($h[3,4]; test("dolar tırnağı"))
and ($h[5] | test("kapanmayan"))
and all($h[6,9]; test("blok yorum"))
and $h[7] == "gecti"
and all($h[10,11]; test("denetim karakteri"))
and ($h[12] | test("UTF-8"))
and ($h[13] | test("8192"))
and ($h[14] | test("parantez"))
