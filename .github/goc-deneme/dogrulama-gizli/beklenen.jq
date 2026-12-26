# Doğrulama dosyası Postgres'in ayırdığı gibi ayrılır: \r, iç içe yorum ve E'\'' ile gizlenen ikinci deyim kırmızı;
# $a$ metnindeki ve E dizesindeki noktalı virgül deyim ayırmaz (yine de dolar tırnağı ve ters bölü yasak); kapanmayan
# yorum kırmızı; iç içe yorum, CRLF ve dizedeki ; -- /* geçer.
(.goc_listesi | map(.dogrulama.hata // .dogrulama.sonuc)) as $h
| .sonuc == "kaldi"
and all($h[0:3][]; test("birden çok deyim"))
and all($h[3:5][]; test("dolar tırnağı"))
and ($h[5] | test("kapanmayan"))
and $h[6] == "gecti"
