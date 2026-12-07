# Kilit başlığı ayrıştırılır, doğrulama dosyası statik denetimden geçer.
.sonuc == "gecti"
and .goc_listesi[0].kilit == ["public.sessions", "users"]
and .goc_listesi[0].kilit_hatasi == null
and .goc_listesi[0].dogrulama.dosya == "db/migrations/20261207120000.verify.sql"
and .goc_listesi[0].dogrulama.sonuc == "gecti"
and (.goc_listesi[0].dogrulama.sha256 | test("^[0-9a-f]{64}$"))
