# lint_disi'ndaki, bu itişte değişmemiş göç lint'ten geçmez (oncesi); öbürleri geçer.
.sonuc == "gecti"
and .squawk.lint_disi == ["20261207120000"]
and .goc_listesi[0].surum == "20261207120000"
and .goc_listesi[0].lint.sonuc == "oncesi" and .goc_listesi[0].dogrulama_hatasi == null
and .goc_listesi[1].lint.sonuc == "gecti"
