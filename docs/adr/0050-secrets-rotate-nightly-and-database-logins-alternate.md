# Secrets rotate nightly, and database logins alternate

_Güncelleme (2026-12-08): veritabanında sahip rolü ile uygulama rolü ayrılır. Göçü, dağıtımdan önce aynı imajdan koşan tek seferlik göç işi sahip rolüyle yapar; uygulama göç kipi kapalı ve yalnız okuyup yazan kendi rolüyle açılır (ADR-0105 karar 6). Karar 1'deki "her login oturumunu sahip role çevirir" düzeni yalnız sahip rolünün login'lerinde kalır; rotasyon iki rolde de sürer. Ayrıntı 2026-12-08 tarihli ekte._

_Güncelleme (2026-12-28): sahip rolünün parolası artık hiçbir yerde saklanmaz ve dönmez; göç gerektiğinde yayın ajanı kısa süreli bir parola üretir, iş bitince siler. Bugünkü grup rolü uygulama rolü olur, iki login'i ve gece döndürmesi değişmez; sahiplik girişi kapalı yeni bir role geçer. Üstteki notun login'ler ve rotasyonla ilgili cümlesi ile "Ek (2026-12-08)"de işaretlerin geçersiz dediği kısımlar artık geçerli değildir; yerine [Ek (2026-12-28)](#ek-2026-12-28) geçer._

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
   - **Sahip rolü** şemadaki nesnelerin sahibidir. Göçler yalnız bu rolle koşar. Login'leri karar 1'deki gibidir: iki login, oturumu sahip role çevirir (`ALTER ROLE … SET role`), nesneler sahip rolünde kalır. _(2026-12-28: sahip rolünün login'i yoktur; [yeni ek, madde 1](#ek-2026-12-28).)_
   - **Uygulama rolü** sahip değildir ve şemada nesne yaratamaz (şemada `CREATE` yok, DDL yok). Tablolarda `SELECT`, `INSERT`, `UPDATE`, `DELETE`; uygulamanın kullandığı sıralarda `USAGE`, `SELECT`, fonksiyonlarda `EXECUTE` alır. _(2026-12-28: göç kayıt tablosu yalnız okunur, fonksiyonlara ayrıca hak verilmez; [yeni ek, madde 1](#ek-2026-12-28).)_ Sahip rolünün yarattığı yeni nesneler bu yetkileri `ALTER DEFAULT PRIVILEGES FOR ROLE <sahip>` ile kendiliğinden verir. Uygulama rolünün de karar 1'deki gibi dönüşümlü iki login'i vardır. _(2026-12-28: yeni login kurulmaz, bugünküler kalır; [yeni ek, madde 1](#ek-2026-12-28).)_
   - Rollerin ve login'lerin yaratılması ile parolalarının ilk üretimi kök güven işidir, insan başlatır (ADR-0105 sapma 6). Var olan nesnelerin sahipliği ve iki rolün yetkileri, varsayılan yetkiler dahil, sahip rolüyle koşan göçle verilir: şema ile yetkisi aynı sürümdedir. Uygulama rolü CI'ın ve yerel kurulumun test veritabanlarında yoktur; yetki veren göç rolün varlığına bakar ya da rolün adı bütün ortamlarda aynıdır (ayrıntı uygulama planında). _(2026-12-28: parola üretimi ve yetkilerin göçle verilmesi geçersiz; [yeni ek, madde 3](#ek-2026-12-28).)_
2. **Kimliklerin yeri.**
   - Uygulamanın ortamında yalnız uygulama rolünün adresi vardır (`DATABASE_URL`, OpenBao referansı, ADR-0049). _(2026-12-28: geçerli; adres bugünküdür, değişmez.)_
   - Sahip rolünün adresi OpenBao'da ayrı bir yoldadır. Onu yalnız yayın ajanının göç işi okur: adres göç kabına `DATABASE_MIGRATIONS_URL` olarak, systemd `LoadCredential` ile gelir. Uygulamanın ortamına, Dokploy'a ve imaja girmez. Gece yedeği bu kimliği kullanmaz; bugünkü gibi veritabanı sunucusunun kendi yönetici kimliğiyle alınır. _(2026-12-28: yedek cümlesi geçerli, sahip adresinin OpenBao'da durması ve `LoadCredential` geçersiz; [yeni ek, madde 2](#ek-2026-12-28).)_
   - Rotator iki rolün login'lerini de her gece döndürür. Uygulama rolünde karar 1'in akışı aynen sürer: boştaki login'e yeni parola, OpenBao'ya yeni adres, yeniden dağıtım, denetim. Sahip rolünde yeniden dağıtım yoktur; göç işi her koşuda adresi o an OpenBao'dan okur. _(2026-12-28: yalnız uygulama rolünün login'leri döner; [yeni ek, madde 4](#ek-2026-12-28).)_
3. **Göç işi.**
   - Yayın ajanı (ADR-0105) göçün ön koşullarını denetler ve yayın öncesi şifreli dökümü alır. Ardından yeni imajın göç komutunu ürünün veri ağında, tek seferlik bir kapta, sahip rolüyle koşar.
   - Komutun çıkışı 0 olmadan ve göç sonrası denetimler (şema sürümü, kirli değil, beklenen nesneler) geçmeden uygulama dağıtılmaz. _(2026-12-28: bu denetimlere rol denetimi eklenir; [yeni ek, madde 3](#ek-2026-12-28).)_ Uygulama göç kipi kapalı (`DATABASE_MIGRATIONS_MODE=off` ya da ürünün karşılığı) ve uygulama rolüyle açılır.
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
   - Sandbox'ta uygulama rolü ve login'leri kurulur, yetkileri veren göç sahip rolüyle koşar. _(2026-12-28: geçersiz; [yeni ek, madde 5](#ek-2026-12-28).)_
   - Ürünün ortamı uygulama rolüne ve kapalı göç kipine geçer; göç işi hatta ajanın adımıdır. _(2026-12-28: ortamda yalnız göç kipi değişir; [yeni ek, madde 5](#ek-2026-12-28).)_
   - Doğrulama: uygulama rolü DDL yapamaz (salt okur yetki sorgusu: şemada `CREATE` yok, hiçbir tablonun sahibi değil); göç ajanın işinde sahip rolüyle koştu ve göç sonrası denetimler geçti; önceki imaj göç kipi kapalıyken yeni şemada açılır. _(2026-12-28: göçün ajanın işinde koşması geçişte değil, ilk göçlü yayında doğrulanır; [yeni ek, madde 5](#ek-2026-12-28).)_
   - Aynı sıra production'da yinelenir. _(2026-12-28: kalıcı ayrım sandbox'ta sonra gelir; [yeni ek, madde 5](#ek-2026-12-28).)_
   - Bir ürün geçene dek o üründe göç açılışta ve sahip rolünün login'iyle koşar. Bu, ADR-0105 sapma 10'daki geçiş sapmasıdır.
   - Durum (2026-12-08): ürünlerin göç giriş noktası core-backend, skymail-backend, skynotify-backend ve account-center'da main'e giriyor. Roller, rotator ve ajan tarafı henüz yok. Bu satır ürün geçtikçe güncellenir. _(2026-12-28: rotator'da iş kalmadı; durum artık [yeni ek, madde 5](#ek-2026-12-28)'te.)_
6. **Geri dönüş.** Uygulamanın ortamı eski satırlarına döner: sahip rolünün adresi ve açılışta göç. _(2026-12-28: geçersiz, geri dönüş sahipliğin geri verilmesidir; [yeni ek, madde 6](#ek-2026-12-28).)_ Şema geri alınmaz; göçler genişletme–daraltma kuralındadır (ADR-0103 karar 7). Uygulama rolüyle açılan bir üründe önceki imaja otomatik dönüş, yalnız o imaj göç kipini kapatabiliyorsa yapılır: core'un göç giriş noktasından önceki imajları açılışta şemaya yazmaya çalışır ve uygulama rolüyle açılmaz; bu durumda dönüş, ortamın da eski satırlarına dönmesidir. _(2026-12-28: bu durumda önce sahiplik geri verilir; [yeni ek, madde 6](#ek-2026-12-28).)_

**Endüstri uygulamasıyla karşılaştırma (bu ek).**
- **Uyanlar:**
  - En az yetki: uygulama veritabanına şemanın sahibi olmayan, yalnız veri okuyup yazan ayrı bir hesapla bağlanır; şemayı değiştiren yetki ayrı bir hesaptadır (OWASP Database Security Cheat Sheet).
  - PostgreSQL'in varsayılan yetkileri (`ALTER DEFAULT PRIVILEGES`) yeni nesnelere yetkiyi kendiliğinden verir; şema sahibi tek roldür.
  - Göç dağıtımdan önce, aynı imajdan, ayrı ve tek seferlik bir işte koşar; başarısızsa yeni sürüm dağıtılmaz. Heroku'nun release phase'i, Kubernetes'te Helm `pre-upgrade` hook'u ve Argo CD `PreSync` hook'u aynı kalıptır.
  - Bir kez derle, terfi ettir: göç için ayrı imaj yoktur (ADR-0103).
- **Sapmalar:**
  1. **Yayın ajanı sahip rolünün kimliğini okuyabilir ve root koşar.** ADR-0105 karar 5'in (kimlikler kısa ömürlü ve en az yetkilidir) bu ekteki görünümüdür: AppRole kapsamı yanlış yazmaya karşı hata sınırıdır; güvenlik sınırı ajanın sabit kodu ve onay doğrulamasıdır. _(2026-12-28: ajan kimliği okumaz, kendisi üretir; yeni ekin sapma 1 ve 2'si.)_
  2. **Uygulama rolü şemadaki bütün tablolarda veri yazabilir.** Tablo ya da sütun başına daraltma yoktur. Gerekçe: her ürünün kendi veritabanı vardır ve o veritabanını yalnız o uygulama kullanır. Kapanış: bir ürün başka bir uygulamayla veritabanı paylaşırsa. _(2026-12-28: göç kayıt tablosu hariç; yeni ekin sapma 4'ü.)_
- **Reddedilenler:**
  - Uygulamanın açılışta `SET ROLE` ile sahip role geçip göç etmesi: sahip kimliği yine uygulamanın ortamında kalır.
  - Göç için ayrı imaj: test edilen ve terfi eden imaj tek olmalı (ADR-0103).
  - Göçü imaja eklenen genel bir CLI'yla (ör. golang-migrate CLI) koşmak: ürünün kilidi, eski imaj toleransı ve taban sürüm denetimi atlanır.

Kaynaklar:
- OWASP Database Security Cheat Sheet — <https://cheatsheetseries.owasp.org/cheatsheets/Database_Security_Cheat_Sheet.html>
- PostgreSQL, `ALTER DEFAULT PRIVILEGES` — <https://www.postgresql.org/docs/current/sql-alterdefaultprivileges.html>
- Heroku, release phase — <https://devcenter.heroku.com/articles/release-phase>
- Helm, chart hooks — <https://helm.sh/docs/topics/charts_hooks/>

<a id="ek-2026-12-28"></a>

## Ek (2026-12-28): sahip kimliği saklanmaz; göç gerektiğinde kısa süreli üretilip silinir

2026-12-08 tarihli ek veritabanı hesabını ikiye ayırdı: şemanın sahibi göçü koşar, uygulama yalnız okuyup yazar. Bu ilke aynen geçerlidir. O ek sahip rolü için de iki login, OpenBao'da ayrı bir adres ve gece döndürmesi istiyordu. Sahip kimliği yalnız göç sırasında gerekir; her gün saklanan ve dönen bir kimlik gereksiz bir hedeftir. Bu ek onu kaldırır.

**Kapsam:** core-backend, skymail-backend, skynotify-backend ve account-center. **Forms ve inscribed kapsam dışıdır;** rolleri, ortamları ve göç düzenleri bu ekle değişmez. Keycloak'ın, core-frontend'in ve etkinlik uygulamalarının veritabanları da dışarıdadır.

1. **Tek yeni rol: `<ürün>_owner`.**
   - Veritabanının ve şemadaki bütün nesnelerin sahibi olur. Girişi kapalıdır (`NOLOGIN`), parolası yoktur, süper kullanıcı değildir. O hiçbir rolün, hiçbir rol de onun üyesi değildir; uygulama bu role geçemez.
   - Bugünkü grup rolü uygulama rolü olur, sahipliği bırakır. İki login'i (`_a`, `_b`) ve oturumu gruba çevirmeleri olduğu gibi kalır.
   - Uygulama rolü veritabanına bağlanır; tablolarda `SELECT`, `INSERT`, `UPDATE`, `DELETE`, sıralarda `USAGE`, `SELECT` yapar. Göç kayıt tablosunu yalnız okur. Veritabanında ve `public` şemasında `CREATE` hakkı ondan da `PUBLIC`'ten de alınır.
   - Fonksiyonlar için ayrıca hak verilmez: PostgreSQL `EXECUTE`'u kendiliğinden herkese verir ve bu veritabanlarında sahibinin yetkisiyle koşan fonksiyon (`SECURITY DEFINER`) yoktur.
2. **Sahip kimliği hiçbir yerde saklanmaz.** OpenBao'da, Dokploy'da, uygulamanın ortamında ve imajda yoktur. Bekleyen göç varsa yayın ajanı:
   - sahip rolünün girişini rastgele bir parolayla açar. Parola göç işinin üst süresinden 5 dakika uzun yaşar (15 + 5 = 20 dakika, `VALID UNTIL`);
   - göçü yeni imajdan, tek seferlik kapta koşar. Adres kaba `DATABASE_MIGRATIONS_URL` olarak, yalnız root'un okuyabildiği geçici bir dosyadan verilir; komut satırına ve günlüğe girmez;
   - iş bitince, hata ve iptalde de, girişi kapatır, parolayı siler (`NOLOGIN PASSWORD NULL`) ve rolün açık oturumlarını sonlandırır. `VALID UNTIL` yalnız parolanın süresidir, açık oturumu kesmez.

   Ajan yarıda ölürse yeniden açıldığında, süren bir göç işi yoksa, açık kalmış girişi kapatır ve bildirir. Bekleyen göç yoksa giriş hiç açılmaz.
3. **Sahipliği ve yetkileri ops betiği verir, göç dosyası değil.**
   - Rol yaratmak ve sahipliği, uygulamanın üyesi olmadığı bir role taşımak yönetici hakkı ister. Ayrıca bu roller CI'ın ve yerel kurulumun veritabanlarında yoktur; orada "uygulandı" sayılan bir yetki göçü hakları sonradan eksik bırakır. Göç denetimi, yeni göçte rol, yetki ve sahiplik değişikliğini gerekçesiz geçirmez ([`goc-denetimi.yml`](../../.github/workflows/goc-denetimi.yml)).
   - Betiği insan başlatır. Rol yaratmak ve hak vermek kök güven işi olarak insanda kalır (ADR-0105 sapma 6). Ajan rol yaratmaz, hak vermez; yalnız var olan sahip rolünün girişini kısa süreli açıp kapatır. Betik rolü yaratır, sahipliği taşır, hakları ve `ALTER DEFAULT PRIVILEGES FOR ROLE <ürün>_owner` ile gelecekteki nesnelerin haklarını verir. Hepsi tek işlemdir: ya bütünüyle olur ya hiç. Yeni saklanan parola üretmez.
   - Salt okur bir rol denetimi bu işlemin içinde koşar. Ajan aynı denetimi göçten önce ve sonra yineler; göçten önce tutmazsa göç de koşmaz, sonra tutmazsa uygulama dağıtılmaz.
4. **Gece döndürmesi değişmez.** Uygulamanın iki login'i karar 1'deki gibi dönüşümlü döner. `DATABASE_URL`, rotator ve OpenBao politikaları bu ek için değişmez.
5. **Geçiş ürün ürün yapılır.**
   - Ön koşul: ajan o ürünün göçünü ayrı işte koşturabiliyordur.
   - Sıra şarttır: önce uygulamanın göç kipi kapanır, sonra sahiplik taşınır. Açılışta göç koşan bir uygulama, sahip olmayan rolle açılmayabilir. account-center açılışta göç koşmadığı için onda ilk adım yoktur.
   - Sandbox'ta geçiş ve geri dönüş denenir, sonra eski düzene dönülür. Sandbox'ı ajan dağıtmaya başlayınca kalıcı ayrım orada da yapılır. Sandbox'ı olmayan ürün (account-center) doğrudan production'da geçer.
   - Doğrulama: rol denetimi, sağlık ve yeni yetki hatası çıkmaması. Göçün ajanın işinde koştuğu ilk göçlü yayında doğrulanır. Önceki imaj da göç kipini kapatabiliyor olmalıdır; kapatamıyorsa ona dönüş madde 6'daki sırayı ister.
   - Bir ürün geçene dek göç bugünkü düzeninde ve sahip olan grup rolüyle koşar.
   - Durum (2026-12-28): dört ürünün göç komutu var. Ayrım betiği ve denetimi test veritabanlarında denendi. Ajanın göç işi henüz yok ve hiçbir ürün geçmedi.
6. **Geri dönüş sahipliğin geri verilmesidir.** Ters betik sahipliği uygulama rolüne döndürür ve `<ürün>_owner` rolünü siler; yeniden dağıtım gerekmez. Göç yeniden açılışta koşacaksa göç kipi ancak bundan sonra açılır. `DATABASE_URL` hiç değişmez. Göç kipini kapatamayan eski bir imaja dönmek için de önce sahiplik geri verilir. Şema geri alınmaz.

**2026-12-08 ekinde değişen maddeler:**

| Madde | Geçersiz kalan | Yerine geçen |
| --- | --- | --- |
| 1 | Sahip rolünün iki login'i; uygulama için yeni rol ve login; parolaların ilk üretimi; fonksiyonlara ayrıca `EXECUTE` verilmesi; göç kayıt tablosunun yazılabilmesi; sahipliğin ve yetkilerin göçle verilmesi | Madde 1, 2, 3 |
| 2 | Sahip adresinin OpenBao'da durması ve `LoadCredential` ile gelmesi; sahip login'lerinin dönmesi | Madde 2, 4 |
| 5 | Uygulama rolünün kurulması ve yetki göçü; ortamın yeni role geçmesi; önce sandbox'ta kalıcı geçiş; geçiş doğrulamasında göç şartı | Madde 5 |
| 6 | Ortamın sahip rolünün adresine dönmesi | Madde 6 |
| Sapma 1 | Ajanın sahip kimliğini okuması | Aşağıdaki sapma 1 ve 2 |

Madde 3 (dağıtımdan önceki göç işi) rol denetimi eklenerek, madde 4 (ürünlerin göç komutu sözleşmesi) aynen geçerlidir.

**Endüstri uygulamasıyla karşılaştırma (bu ek).**
- **Uyanlar:**
  - **En az yetki.** OWASP, uygulama hesabının yalnız gereken hakları taşımasını ve veritabanının sahibi olmamasını ister; sahiplik yetki yükseltmeye yol açabilir. Uygulama bu ekle sahip olmaktan çıkar.
  - **PostgreSQL'in kendi araçları.** Bir nesneyi değiştirme ve silme hakkı sahipliğin parçasıdır, ayrıca verilip alınamaz; bu yüzden ayrım sahipliği taşımakla yapılır. `public` şemasında herkese açık `CREATE` kaldırılır; PostgreSQL 15'ten beri varsayılan budur, eski sürümden yükseltilmiş veritabanında elle kaldırılması gerekir. Yeni nesnelerin hakları varsayılan yetkilerle gelir.
  - **Kısa ömürlü kimlik.** OpenBao ve Vault'un veritabanı motoru, kimliği istek üzerine üretir ve süresi bitince geçersiz kılar (dynamic role). Yüksek yetkili sahip kimliği için aynı fikir uygulanır: istenince üretilir, süresi vardır, iş bitince silinir.
- **Sapmalar:**
  1. **Parolayı kasanın veritabanı motoru değil, yayın ajanı üretir.** Motor her istekte ayrı adlı bir kullanıcı yaratır, süresini kira (lease) olarak izler ve bitince kendisi iptal eder. Bizde tek ve sabit adlı sahip rolünün girişi açılıp kapanır; kapatmak ajanın işidir. Gerekçe: motor, veritabanında kullanıcı yaratıp silebilen ikinci bir kalıcı yönetim hesabı ister; ajanın yönetici erişimi zaten vardır ve motor onu kaldırmaz. Bedeli: kira kaydı ve merkezî iptal yoktur; her koşunun ayrı kullanıcı adı olmadığı için veritabanı kayıtları koşuları adla ayırmaz. Ajan ölürse parolanın süresi yeni girişi durdurur, açık giriş ajan yeniden açılınca kapanır.
  2. **Ajan veritabanına yönetici olarak yazar.** Bugüne dek yalnız okuyordu. Genel bir yazma işlevi eklenmez; yalnız iki sabit komut vardır: sahip girişini aç, sahip girişini kapat. Rol adı ajanın kataloğundan gelir ve `_owner` ile biter; süper kullanıcıya, rol yaratabilen role ya da uygulama rolüne yazılmaz.
  3. **Sandbox geçişe kadar eski düzendedir.** Orada göç uygulama açılırken ve sahip rolle koşar, çünkü sandbox'ı henüz ajan dağıtmıyor. Bir yetki hatası bu yüzden ilk kez production'da görülebilir; test veritabanlarındaki deneme, rol denetimi ve dağıtımsız geri dönüş bunu karşılar. Kapanış: sandbox'ı ajan dağıtınca.
  4. **Uygulama göç kayıt tablosu dışındaki bütün tablolara yazabilir.** Önceki ekin 2. sapmasıdır, sürer. OWASP kritik uygulamalarda tablo, sütun ve satır düzeyinde daraltmayı da sayar.
- **Reddedilen:** sahip parolasını OpenBao'da saklayıp her gece döndürmek (önceki ekin yolu; OpenBao'da karşılığı static role). Sürekli geçerli bir sahip kimliği bırakır; rotator'a, politikalara ve sır deposuna yeni parçalar ekler.

Kaynaklar (bu ek; 2026-12-28'de okundu):
- OWASP Database Security Cheat Sheet, "Creating Secure Permissions" — <https://cheatsheetseries.owasp.org/cheatsheets/Database_Security_Cheat_Sheet.html>
- PostgreSQL 18, yetkiler ve sahiplik — <https://www.postgresql.org/docs/18/ddl-priv.html>
- PostgreSQL 18, şemalar ve `public` — <https://www.postgresql.org/docs/18/ddl-schemas.html>
- PostgreSQL 18, `ALTER DEFAULT PRIVILEGES` — <https://www.postgresql.org/docs/18/sql-alterdefaultprivileges.html>
- PostgreSQL 18, `CREATE ROLE` (`VALID UNTIL`, `PASSWORD NULL`) — <https://www.postgresql.org/docs/18/sql-createrole.html>
- OpenBao, veritabanı motoru — <https://openbao.org/docs/secrets/databases/> · PostgreSQL — <https://openbao.org/docs/secrets/databases/postgresql/>
- Vault, veritabanı motoru — <https://developer.hashicorp.com/vault/docs/secrets/databases>
