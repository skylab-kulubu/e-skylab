# lint_disi yalnız listedeki, değişmemiş göçe uygulanır: PR'ın eklediği başka sürüm lint'ten geçer.
.sonuc == "kaldi"
and (.goc_listesi | map({(.surum): .lint.sonuc}) | add) == {"20261207110000": "kaldi", "20261207120000": "oncesi"}
