# Tırnaklı işlev adı, pg_*() yazan işlevler, parantez dışı FROM (çok satır), query_to_*() kırmızı;
# pg_get_*() ve pg_catalog okuması geçer.
.sonuc == "kaldi"
and (.goc_listesi | map(.dogrulama.sonuc)) == ["kaldi", "kaldi", "kaldi", "kaldi", "gecti"]
and (.goc_listesi[0].dogrulama.hata | test("tırnaklı"))
and (.goc_listesi[1].dogrulama.hata | test("pg_terminate_backend"))
and (.goc_listesi[2].dogrulama.hata | test("biçim"))
and (.goc_listesi[3].dogrulama.hata | test("query_to_xml"))
