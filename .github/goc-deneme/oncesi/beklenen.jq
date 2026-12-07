# lint_baslangici'na kadarki göç lint'ten geçmez (oncesi); sonrakiler geçer.
.sonuc == "gecti"
and .squawk.lint_baslangici == "20261207120000"
and .goc_listesi[0].surum == "20261207120000"
and .goc_listesi[0].lint.sonuc == "oncesi"
and .goc_listesi[1].lint.sonuc == "gecti"
