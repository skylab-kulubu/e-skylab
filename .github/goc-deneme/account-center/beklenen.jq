# account-center düzeni: migrations/NNNN_ad.sql, doğrulama migrations/verify/NNNN.verify.sql.
.sonuc == "gecti"
and .motor == "account-center"
and .dizin == "migrations"
and .production_son_surum == "0010"
and .goc_listesi[0].surum == "0011"
and .goc_listesi[0].dosya == "migrations/0011_bildirim_okundu.sql"
and .goc_listesi[0].geri == null
and .goc_listesi[0].kilit == ["account_notices"]
and .goc_listesi[0].dogrulama.sonuc == "gecti"
