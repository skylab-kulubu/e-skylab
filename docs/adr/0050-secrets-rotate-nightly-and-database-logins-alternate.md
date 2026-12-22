# Secrets rotate nightly, and database logins alternate

_Güncelleme (2026-12-08): veritabanında sahip rolü ile uygulama rolü ayrılır. Göçü, dağıtımdan önce aynı imajdan koşan tek seferlik göç işi sahip rolüyle yapar; uygulama göç kipi kapalı ve yalnız okuyup yazan kendi rolüyle açılır (ADR-0105 karar 6). Karar 1'deki "her login oturumunu sahip role çevirir" düzeni yalnız sahip rolünün login'lerinde kalır; rotasyon iki rolde de sürer. Ayrıntı en alttaki ekte._

ADR-0049 put every secret in OpenBao behind references but left rotation for later. The owner asked for bank-style rotation: every day.

Dokploy resolves a reference only when it deploys, so a rotated value reaches a service only through a redeploy. Postgres gives a login one password at a time, so changing it would refuse new connections until the service restarts. Some secrets also cannot be changed blindly:
- the Auth.js and session secrets log everyone out;
- `TOKEN_ENCRYPTION_KEY` makes stored ciphertext unreadable;
- SMTP and Cloudflare R2 credentials belong to outside providers.

We decided on a rotator: a job on the Dokploy server, started nightly by a systemd timer. It works through three classes, sandbox first.

1. **Database passwords, every night, without downtime.** Each service's database owner becomes a group role with two login roles in it. Each login role defaults its session to the owner (`ALTER ROLE … SET role`), so migrations keep creating objects owned by the owner. Every night the rotator:
   - sets a new password on the idle login;
   - writes a `DATABASE_URL` that uses it into OpenBao;
   - redeploys the service and checks it.

   The login that was active until then stays valid until the next night, so no connection is ever refused and a rollback only points back at it. Keycloak's own database login rotates the same way, weekly on Sunday, because its restart blocks sign-in for a minute or two.
2. **Keycloak client secrets, every night.** The rotator regenerates each service's client secret through the admin API, stores it and redeploys that service at once. It accepts the few seconds of failed token calls during the nightly run rather than enabling Keycloak's preview client-secret rotation in production.
3. **Redis ACL passwords, every night, without downtime.** Redis lets a user hold two passwords, so the rotator:
   - adds the new one;
   - redeploys the service;
   - then removes the old one.

**On any failure** the rotator:
- puts that service back on its previous value, which is still valid;
- leaves the remaining services for the next night;
- mails the members of Keycloak's `/ADMIN` group through SMTP directly, so an alert still arrives when SkyMail itself is the broken service.

A weekly summary goes to the same people.

**The rotator's own access:**
- an OpenBao periodic token limited to what it rotates;
- a dedicated Keycloak client per realm with the realm-management roles it needs;
- a Dokploy API key.

All three are kept in OpenBao under a path the Dokploy providers cannot read.

**Never rotated automatically:**
- Auth.js and session secrets, `TOKEN_ENCRYPTION_KEY`, SMTP, R2;
- the GitHub-held SkyMail seed secret;
- credentials Dokploy manages for its own database services.

Rejected:
- **Weekly or monthly rotation:** the owner chose daily.
- **Rotate-and-restart with a single login:** refuses connections for seconds every night.
- **Runtime credential renewal inside each service** (OpenBao Agent, pool password callbacks): the strongest, but it needs code in the Go, Node, .NET and Java services; a later stage if ever.
- **OpenBao's database secrets engine as the source:** Dokploy reads only KV, so a second copy step would be needed anyway.
- **Keycloak's preview client-secret rotation:** a preview feature in production.
- **Silent rollback:** a failure nobody hears about repeats every night.

## Ek (2026-12-08): sahip rolü ile uygulama rolü ayrılır; göçü dağıtımdan önceki göç işi koşar

Karar (platform sahibi, 2026-12-07; ADR-0105 karar 6). Karar 1'de her servisin uygulaması veritabanına sahip rolün login'iyle bağlanır ve oturumu sahip role çevirir. Bu yüzden çalışan uygulama tablo düşürebilir, sahipliği ve yetkileri değiştirebilir; göç de uygulama açılırken bu kimlikle koşar. Ek bunu ayırır. Karar 1'in iki login'li dönüşümü ve öteki sınıflar aynen geçerlidir.

1. **İki rol.**
   - **Sahip rolü** şemadaki nesnelerin sahibidir. Göçler yalnız bu rolle koşar. Login'leri karar 1'deki gibidir: iki login, oturumu sahip role çevirir (`ALTER ROLE … SET role`), nesneler sahip rolünde kalır.
   - **Uygulama rolü** sahip değildir ve şemada nesne yaratamaz (şemada `CREATE` yok, DDL yok). Tablolarda `SELECT`, `INSERT`, `UPDATE`, `DELETE`; uygulamanın kullandığı sıralarda `USAGE`, `SELECT`, fonksiyonlarda `EXECUTE` alır. Sahip rolünün yarattığı yeni nesneler bu yetkileri `ALTER DEFAULT PRIVILEGES FOR ROLE <sahip>` ile kendiliğinden verir. Uygulama rolünün de karar 1'deki gibi dönüşümlü iki login'i vardır.
   - Rollerin ve login'lerin yaratılması ile parolalarının ilk üretimi kök güven işidir, insan başlatır (ADR-0105 sapma 6). Var olan nesnelerin sahipliği ve iki rolün yetkileri, varsayılan yetkiler dahil, sahip rolüyle koşan göçle verilir: şema ile yetkisi aynı sürümdedir. Uygulama rolü CI'ın ve yerel kurulumun test veritabanlarında yoktur; yetki veren göç rolün varlığına bakar ya da rolün adı bütün ortamlarda aynıdır (ayrıntı uygulama planında).
2. **Kimliklerin yeri.**
   - Uygulamanın ortamında yalnız uygulama rolünün adresi vardır (`DATABASE_URL`, OpenBao referansı, ADR-0049).
   - Sahip rolünün adresi OpenBao'da ayrı bir yoldadır. Onu yalnız yayın ajanının göç işi okur: adres göç kabına `DATABASE_MIGRATIONS_URL` olarak, systemd `LoadCredential` ile gelir. Uygulamanın ortamına, Dokploy'a ve imaja girmez. Gece yedeği bu kimliği kullanmaz; bugünkü gibi veritabanı sunucusunun kendi yönetici kimliğiyle alınır.
   - Rotator iki rolün login'lerini de her gece döndürür. Uygulama rolünde karar 1'in akışı aynen sürer: boştaki login'e yeni parola, OpenBao'ya yeni adres, yeniden dağıtım, denetim. Sahip rolünde yeniden dağıtım yoktur; göç işi her koşuda adresi o an OpenBao'dan okur.
3. **Göç işi.**
   - Yayın ajanı (ADR-0105) göçün ön koşullarını denetler ve yayın öncesi şifreli dökümü alır. Ardından yeni imajın göç komutunu ürünün veri ağında, tek seferlik bir kapta, sahip rolüyle koşar.
   - Komutun çıkışı 0 olmadan ve göç sonrası denetimler (şema sürümü, kirli değil, beklenen nesneler) geçmeden uygulama dağıtılmaz. Uygulama göç kipi kapalı (`DATABASE_MIGRATIONS_MODE=off` ya da ürünün karşılığı) ve uygulama rolüyle açılır.
4. **Ürünlerin ortak sözleşmesi.** Her ürünün imajında yalnız göç yapan bir giriş noktası vardır: Go ürünlerinde `<ikili> migrate`, account-center'da `node scripts/migrate.mjs`.
   - Adresi `DATABASE_MIGRATIONS_URL`'den, yoksa `DATABASE_URL`'den alır. Başka ayar okumaz (skynotify-backend'in eski kurulum taban sürümü hariç).
   - Port açmaz; tüketici, zamanlayıcı ya da işçi başlatmaz.
   - Kilit, kilit beklemesi, dosyaların `lock_timeout`'u ve kirli sürüm kuralı uygulamanın açılıştaki göçüyle aynıdır. Durdurma sinyali kilit beklemesini bitirir. Go ürünlerinde başlamış göç sinyalle kesilmez; account-center'da her dosya kendi transaction'ındadır, yarıda kalan geri alınır.
   - Çıkış 0 (uygulandı ya da yapacak iş yok), 1 (göç başarısız), 2 (kullanım ya da ayar hatası). 0 dışındaki her çıkış (sinyalle ölüm dahil) ya da `"ok":true` taşıyan rapor satırının olmaması başarısızlıktır.
   - Stdout'un son satırı makinece okunur rapordur, tek JSON nesnesi: `{"event":"migrations","ok":true,"from":…,"to":…,"latest":…,"applied":[…],…}`; hatada `"ok":false` ve `"error"`. Değerler ürünün sürüm biçimindedir: golang-migrate ürünlerinde ve core'da sayı (sürüm yoksa `0`), account-center'da dosya adı (yoksa `null`). `ahead` (veritabanı imajdan yeni) Go ürünlerinde, `recorded` (şemada zaten bulunup yalnız kaydedilen sürümler) core'da vardır.
   - Kilit beklemesi golang-migrate ürünlerinde en çok 5 dakikadır; core ve account-center sinyale dek bekler. Ajan göç işine kendi üst süresini koyar.
   - Uygulamanın göç kipi kapalıyken açılış veritabanına göç için hiç bağlanmaz. core'da kip `DATABASE_MIGRATIONS_MODE`'dur ve tanımsızken `apply`'dır (bugünkü davranış). skymail-backend ve skynotify-backend'de tanımsızken `off`'tur. account-center açılışta zaten göç çalıştırmaz.
5. **Geçiş: ürün ürün, önce sandbox.**
   - Ürün göç giriş noktasını taşıyan sürümü yayınlar.
   - Sandbox'ta uygulama rolü ve login'leri kurulur, yetkileri veren göç sahip rolüyle koşar.
   - Ürünün ortamı uygulama rolüne ve kapalı göç kipine geçer; göç işi hatta ajanın adımıdır.
   - Doğrulama: uygulama rolü DDL yapamaz (salt okur yetki sorgusu: şemada `CREATE` yok, hiçbir tablonun sahibi değil); göç ajanın işinde sahip rolüyle koştu ve göç sonrası denetimler geçti; önceki imaj göç kipi kapalıyken yeni şemada açılır.
   - Aynı sıra production'da yinelenir.
   - Bir ürün geçene dek o üründe göç açılışta ve sahip rolünün login'iyle koşar. Bu, ADR-0105 sapma 10'daki geçiş sapmasıdır.
   - Durum (2026-12-08): ürünlerin göç giriş noktası core-backend, skymail-backend, skynotify-backend ve account-center'da main'e giriyor. Roller, rotator ve ajan tarafı henüz yok. Bu satır ürün geçtikçe güncellenir.
6. **Geri dönüş.** Uygulamanın ortamı eski satırlarına döner: sahip rolünün adresi ve açılışta göç. Şema geri alınmaz; göçler genişletme–daraltma kuralındadır (ADR-0103 karar 7). Uygulama rolüyle açılan bir üründe önceki imaja otomatik dönüş, yalnız o imaj göç kipini kapatabiliyorsa yapılır: core'un göç giriş noktasından önceki imajları açılışta şemaya yazmaya çalışır ve uygulama rolüyle açılmaz; bu durumda dönüş, ortamın da eski satırlarına dönmesidir.

**Endüstri uygulamasıyla karşılaştırma (bu ek).**
- **Uyanlar:**
  - En az yetki: uygulama veritabanına şemanın sahibi olmayan, yalnız veri okuyup yazan ayrı bir hesapla bağlanır; şemayı değiştiren yetki ayrı bir hesaptadır (OWASP Database Security Cheat Sheet).
  - PostgreSQL'in varsayılan yetkileri (`ALTER DEFAULT PRIVILEGES`) yeni nesnelere yetkiyi kendiliğinden verir; şema sahibi tek roldür.
  - Göç dağıtımdan önce, aynı imajdan, ayrı ve tek seferlik bir işte koşar; başarısızsa yeni sürüm dağıtılmaz. Heroku'nun release phase'i, Kubernetes'te Helm `pre-upgrade` hook'u ve Argo CD `PreSync` hook'u aynı kalıptır.
  - Bir kez derle, terfi ettir: göç için ayrı imaj yoktur (ADR-0103).
- **Sapmalar:**
  1. **Yayın ajanı sahip rolünün kimliğini okuyabilir ve root koşar.** ADR-0105 karar 5'in (kimlikler kısa ömürlü ve en az yetkilidir) bu ekteki görünümüdür: AppRole kapsamı yanlış yazmaya karşı hata sınırıdır; güvenlik sınırı ajanın sabit kodu ve onay doğrulamasıdır.
  2. **Uygulama rolü şemadaki bütün tablolarda veri yazabilir.** Tablo ya da sütun başına daraltma yoktur. Gerekçe: her ürünün kendi veritabanı vardır ve o veritabanını yalnız o uygulama kullanır. Kapanış: bir ürün başka bir uygulamayla veritabanı paylaşırsa.
- **Reddedilenler:**
  - Uygulamanın açılışta `SET ROLE` ile sahip role geçip göç etmesi: sahip kimliği yine uygulamanın ortamında kalır.
  - Göç için ayrı imaj: test edilen ve terfi eden imaj tek olmalı (ADR-0103).
  - Göçü imaja eklenen genel bir CLI'yla (ör. golang-migrate CLI) koşmak: ürünün kilidi, eski imaj toleransı ve taban sürüm denetimi atlanır.

Kaynaklar:
- OWASP Database Security Cheat Sheet — <https://cheatsheetseries.owasp.org/cheatsheets/Database_Security_Cheat_Sheet.html>
- PostgreSQL, `ALTER DEFAULT PRIVILEGES` — <https://www.postgresql.org/docs/current/sql-alterdefaultprivileges.html>
- Heroku, release phase — <https://devcenter.heroku.com/articles/release-phase>
- Helm, chart hooks — <https://helm.sh/docs/topics/charts_hooks/>
