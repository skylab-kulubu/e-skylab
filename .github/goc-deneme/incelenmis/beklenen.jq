# core-backend #582'nin incelenmiş göçü (bed5eb3) yeşil.
.sonuc == "gecti"
and .olay == "pull_request"
and .production_son_surum == "20261206180000"
and (.goc_listesi | length) == 1
and .goc_listesi[0].surum == "20261207120000"
and .goc_listesi[0].lint.sonuc == "gecti"
and (.goc_listesi[0].lint.ihlaller | length) == 0
and .goc_listesi[0].geri.dosya == "db/migrations/20261207120000_news_media_removals.down.sql"
and (.goc_listesi[0].sha256 | test("^[0-9a-f]{64}$"))
and .goc_listesi[0].pr_degisti
and .goc_listesi[0].kilit == null
and .goc_listesi[0].dogrulama.sonuc == "gecti"
and .degismezlik.sonuc == "gecti"
and .sira.sonuc == "gecti"
