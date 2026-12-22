---
status: accepted
---

# Admin paneli token'larını kendi sunucusunda tutar; token'ı yalnız çağırdığı API'lere açıktır

_Güncelleme (2026-12-22): Panelin sunucusu core, Forms ve CMS'in yanında SkyNotify API'si için de token alır. Ayrıntı en alttaki ekte._

_Güncelleme (2026-12-07): Olağan oturum 30 dakika boşta kalınca ya da en geç 12 saatte biter; panel girişi en geç 12 saatte yeniden ister. Geçiş planındaki 8 saat ve 28800 yerine aşağıdaki ek geçerlidir._

Admin paneli (`admin.yildizskylab.com`, `core-frontend`) Keycloak access token'ını tarayıcı cookie'lerinde tutuyor ve tarayıcı JS'ine veriyordu; tarayıcı core, Forms ve CMS'e doğrudan `Bearer` ile gidiyordu. Token `admin` client'ının tam kapsamıyla kesildiği için 11 audience ve bütün client rollerini taşıyordu. 3,3 KB'a ulaştı, core'un 4 KiB başlık sınırını aştı (2026-09-28, core-backend#152) ve tarayıcıların cookie başına 4096 baytlık sınırına yaklaşık 0,8 KB kaldı. O sınır aşılınca tarayıcı cookie'yi sessizce düşürür, adminler giriş döngüsüne girer. Karar: admin paneli `my.` gibi bir BFF olur (ADR-0041'in admin paneline genişletilmesi) ve `admin` client'ının token'ı yalnız panelin çağırdığı API'lere açılır. Bu, RFC 10017'nin (BCP 212) kişisel veri işleyen uygulamalar için önerdiği desen ve RFC 9700'ün audience kısıtlama önerisidir (araştırma 2026-09-28).

- **Token tarayıcıya çıkmaz.** Tarayıcıda yalnız opak bir Sign-in session tutamacı durur. Access ve refresh token'lar panelin sunucusunda şifreli tutulur; oturumlar ortak Postgres'te panelin kendi veritabanındadır (ADR-0002, `my.` ile aynı desen). Panelin core, Forms ve CMS çağrıları panelin sunucusundan geçer; sunucu yalnız bu üç API'ye ve bilinen yollara iletir. Token'ı tarayıcıya veren `/api/auth/token` kalkar. `my.`'nin auth kodu `core-frontend`'e kopyalanır.
- **Cookie RFC 10017'ye uyar:** `__Host-Http-` öneki, `HttpOnly`, `Secure`, `SameSite=Strict`, `Path=/`, `Domain` yok. Panel gizli (confidential) client'tır.
- **`admin` token'ı daralır.** Keycloak'ta `admin` client'ının "Full scope allowed" ayarı kapanır. Token'a yalnız `core` ve `forms` client rolleri eşlenir, `aud` sabit olarak `core`, `forms`, `skycms` olur, `realm_access` boşalır. Panelin kendi `content:*` rolleri ve gruplar etkilenmez. Ayar `e-skylab-keycloak` uzlaştırıcısında kodla yönetilir ve önce sandbox'taki `superadmin` client'ında uygulanır.
- **Her API'ye kendi token'ı.** BFF, oturumun token'ını Keycloak Standard Token Exchange ile core, Forms ve CMS için tek audience'lı üç token'a çevirir; her API yalnız kendisine kesilmiş token'ı görür. Bu, RFC 9700'ün ilk tercihi ve Microsoft Entra'nın API başına token modelidir. `admin` token'ındaki üç audience bu değişimin zeminidir: exchange audience ekleyemez, yalnız daraltır.
- **Geçiş serttir.** Yeni sürüm eski token cookie'lerini ilk istekte siler ve her admin bir kez yeniden giriş yapar (#68'deki gibi). Eski ve yeni yöntem birlikte çalıştırılmaz.

## Consequences

- Diğer giriş client'ları (`frontend-main`, `frontend-arge`, `skymail`, `skyforms`) aynı daraltmayı admin'den sonra tek tek, ölçülerek alır. `skyforms` Fatih'e sorulmadan değişmez. Bu uygulamalar büyük cookie'yi Auth.js ile parçaladığı için sessiz düşme riski taşımaz; onlarda kazanç güvenliktir.
- Her admin API çağrısı panelin sunucusundan geçer; bu, ek gecikme ve tek bir geçiş noktası demektir. 20 MiB'lık medya yüklemeleri route handler'dan akışla geçer, çünkü Next.js rewrite'ı gövdeyi 10 MB'ta keser. R2'ye doğrudan parça yükleme adresleri token taşımaz ve etkilenmez.
- `SameSite=Strict` yüzünden başka bir siteden (e-posta istemcisi, mesajlaşma uygulaması) tıklanan admin linki ilk istekte oturumsuz açılır ve bir kez Keycloak'a gidip döner. `*.yildizskylab.com` altından gelen linkler aynı sitedir, etkilenmez.
- Yetkinin Microsoft modeline geçmesi (client rolleri, Group overage, panelin yetki kararlarını core'dan alması) ayrı bir karardır: ADR-0059.

## Considered Options

- **Yalnız sunucu başlık sınırlarını büyütmek:** core'da yapıldı (16 KiB), ama tarayıcının cookie sınırını ve token'ın tarayıcı JS'inde durmasını çözmez.
- **Token tarayıcıda kalır, yalnız kapsam daraltılır:** Token XSS'e açık kalır. RFC 10017 BFF'yi bu desenden daha güvenli sayar.
- **Oturumu şifreli cookie'de tutmak:** RFC 10017 izin verir, ama 4 KB sınırını geri getirir.
- **Tek token, üç audience:** RFC 9700 tek API mümkün değilse küçük bir kümeye izin verir ve daha az iştir. Microsoft'un API başına token modeline birebir uymak için API başına token seçildi.
- **Lightweight access token ve introspection (ya da phantom token):** Lightweight token'da `aud` yoktur; core'un audience denetimi (ADR-0019) kırılır, üç API'de introspection ve önbellek gerekir.
- **`my.`'nin auth kodunu ortak bir pakete çıkarmak:** İki tüketici için paket bakımı fazla gelir. Üçüncü bir BFF geldiğinde yeniden düşünülür.

## Ek: geçiş planı (2026-10-05)

Uygulama planı yazıldı. Karar değişmedi; geçişin biçimi ve birkaç ayrıntı 2026-10-05'te netleşti.

- **Geçiş bir bayrakla, main'e küçük PR'larla yapılır; entegrasyon dalı yoktur.** `core-frontend` sunucu tarafında `ADMIN_SESSION_MODE=cookie|server` okur. `cookie` bugünkü davranıştır ve varsayılandır; başka bir değerle uygulama açılmaz. `server` kipi `DATABASE_URL`, `SESSION_SECRET`, `TOKEN_ENCRYPTION_KEY`, `OAUTH2_CLIENT_SECRET` ve `APP_URL` ister; biri eksikse açılış durur. Bayrak sır değildir, Dokploy'a düz değer olarak girer. Tarayıcı kodu iki kipte de aynıdır. Her PR tek başına yayınlanabilir. Sunucu kipi önce sandbox'ta açılır. production imajı bayrak `cookie`'deyken yayınlanır, bayrak sonra çevrilir. Geri dönüş, bayrağı `cookie`'ye çevirip yeniden dağıtmaktır; aynı yayındaki başka işler geri alınmaz. `cookie` kipi ve bayrak, sunucu kipi production'da en az iki hafta sorunsuz çalıştıktan sonra silinir.
- **"Geçiş serttir" maddesi dağıtım başına geçerlidir.** Kod geçiş süresince iki kipi birden taşır; bu, ilk metindeki "eski ve yeni yöntem birlikte çalıştırılmaz" cümlesinden bir sapmadır. Ama her dağıtım tek kipte çalışır. Sunucu kipine geçen dağıtım eski token cookie'lerini ilk istekte siler ve her admin bir kez yeniden giriş yapar.
- **`/api/auth/token` sunucu oturumundan önce kalkar.** İlk iki PR bayrak gerektirmez. Önce panel core, Forms ve CMS'i aynı kökenden `/api/bff/{core|forms|cms}/…` yoluyla çağırır; sunucu bugünkü cookie'deki token'ı ekler ve yalnız bu üç API'nin bilinen yollarına iletir. Sonra token'ı JS'e veren `/api/auth/token` silinir. İkisi sunucu oturumunu beklemeden production'a çıkar; XSS ile token okuma yolu en erken bu yayınla kapanır. Bu ara dönemde token hâlâ `HttpOnly` cookie'de durur. RFC 10017'nin "token tarayıcıda saklanmaz" şartı ancak production sunucu kipine geçince karşılanır.
- **CSRF koruması proxy'yle birlikte gelir.** Bugün API çağrıları `Bearer` ile gittiği için CSRF'e kapalı. Proxy ise cookie ile kimliği doğrulanan, durum değiştiren yeni bir yüzey açar ve bugünkü cookie'ler `Lax`'tır. Bu yüzden her BFF isteğinde üç denetim vardır: `Sec-Fetch-Site` yoksa ya da `same-origin` ise kabul edilir (`same-site` de reddedilir, çünkü kardeş alt alan adları aynı sitedir); CORS ön isteği gerektiren `X-Admin-Request: 1` başlığı zorunludur; GET dışındaki yöntemlerde `Origin` panelin adresiyle birebir eşleşir. Sunucu kipi buna oturuma bağlı bir HMAC CSRF token'ı ekler.
- **Oturum cookie'si `SameSite=Strict` kalır; callback'in son adımı bir HTML sayfasıdır.** Başka bir siteden (e-posta istemcisi) başlayan gezinmede 30x yönlendirmeleri başlatıcıyı değiştirmez. Callback `302` ile bitseydi Strict cookie son isteğe gitmez, kişi giriş döngüsüne düşerdi. Bu yüzden callback `200 text/html` döner ve sayfa `meta refresh` ile hedefe gider (`Cache-Control: no-store`, `Referrer-Policy: no-referrer`). Bu yeni gezinmenin başlatıcısı panelin kendisidir. Girişin state, PKCE ve `returnTo` bilgileri veritabanında şifreli durur. Tarayıcıyı bu işleme bağlayan `__Host-admin-login` cookie'si 15 dakikalıktır ve `Lax`'tır, çünkü Keycloak'tan dönen callback isteğine gitmesi gerekir. `returnTo` yalnız panel içi bir yol olabilir: `/` ile başlar, `//` ya da `/api/` ile başlamaz, en çok 512 karakterdir. Sandbox'ta Safari'de ya da dış bağlantı testinde (Gmail web) döngü görülürse oturum cookie'si `Lax`'a döner ve bu ADR'ye not düşülür. Yerel geliştirmede (`localhost` ile `e.yildizskylab.com` arası) her giriş bu yoldan geçer.
- **Oturum süreleri realm'in SSO süreleridir.** Panelin oturumu 30 dakika boşta kalınca ya da en geç 8 saatte biter; Keycloak oturumu daha önce biterse o anda biter. Realm yapılandırmasında (`e-skylab-keycloak`) `ssoSessionIdleTimeout` 1800 sn, `ssoSessionMaxLifespan` 28800 sn; canlı değer sandbox geçişinde bir kez doğrulanır. Bugün refresh token da bu sürelerle ölüyor, yani adminin fiilen yaşadığı süre değişmez. Cookie'deki tutamaç 15 dakikada bir döner; eskisi 30 saniye daha kabul edilir (`my.` ile aynı).
- **Çıkış yalnız panelin oturumunu bitirir.** `POST /api/auth/logout` CSRF denetiminden geçer, sunucudaki oturum kaydını siler, refresh token'ı RFC 7009 ile iptal eder ve cookie'yi siler. Keycloak'taki SSO oturumu kapanmaz: kişi öbür uygulamalarda girişli kalır, panelde yeniden "Giriş"e basarsa parola sorulmadan girer. `my.` de böyle çalışır; "her yerden çık" `my.`'nin oturumlar sayfasındadır. Keycloak'ta bitirilen bir oturum panele back-channel logout ile ulaşır: `/api/auth/backchannel-logout` logout token'ını doğrular ve o `sid`'e (yoksa `sub`'a) bağlı panel oturumlarını siler. `admin` client'ının back-channel adresi `e-skylab-keycloak` uzlaştırıcısıyla yazılır.

Değerlendirilen ve seçilmeyenler:

- **Uzun ömürlü entegrasyon dalı (bilet planındaki yol):** `core-frontend`'in main'ine sürekli UI işi birleşiyor. Uzun ömürlü bir dal çakışma üretir ve auth başka işlerden ayrı geri alınamaz.
- **`/api/auth/token`'ı sunucu oturumuyla birlikte kaldırmak:** token haftalarca daha JS'te kalırdı.
- **Oturum cookie'sinde `Lax` (`my.` gibi):** ara sayfa gerekmez. Ama ilk metin Strict diyor; Strict, ara sayfayla döngüsüz çalıştığı sürece daha sıkıdır.
- **Çıkışta Keycloak SSO oturumunu da kapatmak (RP-initiated logout):** kişiyi bütün SKY LAB uygulamalarından çıkarır; `my.` de kapatmıyor.

Standartlarla karşılaştırma. Uyanlar: refresh token iptali (RFC 7009), OpenID Connect Back-Channel Logout 1.0, OWASP'ın Fetch Metadata, `Origin` denetimi ve özel başlık önerisi. Farklar: bayrak ilk metnin "birlikte çalıştırılmaz" kuralından sapar. Ara dönemde token cookie'de durduğu için RFC 10017'nin BFF şartı production'da ancak sunucu kipiyle tam karşılanır. Oturum cookie'si, ASP.NET Core'un kimlik cookie'sindeki varsayılan `Lax`'tan sıkıdır; bedeli dış bağlantıda bir Keycloak turu ve callback'te bir ara sayfadır. Çıkış Keycloak oturumunu kapatmaz; Microsoft'ta MSAL'ın çıkışı Entra oturumunu da kapatır.

## Ek (2026-12-07): oturum 30 dakika boşta, en geç 12 saat (KM5)

Geçiş planı "30 dakika boşta, en geç 8 saat" ve "realm'de `ssoSessionIdleTimeout` 1800" diyordu; realm'de ise 7200 ve 28800 vardı. Sektör uyum denetimi (2026-12, KM5) bu çelişkiyi sapma saydı. Karar (Yusuf, 2026-12-07):

1. **Olağan oturum 30 dakika boşta kalınca ya da en geç 12 saatte biter.**
   - `e-skylab-keycloak` realm yapılandırmasında `ssoSessionIdleTimeout` 1800 sn, `ssoSessionMaxLifespan` 43200 sn.
   - Bunlar NIST SP 800-63B-3'ün AAL2 süreleridir (30 dakika hareketsizlik, 12 saatte yeniden kimlik doğrulama). OWASP ASVS 4.0.3'ün 3.3.2 maddesi L2'de aynı süreleri ister.
   - Güncel sürüm 800-63B-4 (2025) AAL2 için en çok 24 saat ve 1 saat hareketsizlik önerir; değerlerimiz bundan sıkıdır. ASVS 5.0 (V7.3) sayı vermez, süreyi risk analizine bırakır.
2. **Beni hatırla aynen kalır:** 7 gün boşta, en çok 30 gün. Bu oturum AAL2 süresinde değildir (aşağıda sapma 3).
3. **Panel en geç 12 saatte yeniden giriş ister.**
   - Panelin girişi `max_age=43200` ister ve ID token'ın `auth_time`'ını denetler.
   - `admin` istemcisinin oturumu (`client.session.max.lifespan`) 43200 sn'dir. Beni hatırla oturumunda bile panelin refresh token'ı, panelin istemci oturumu başladıktan 12 saat sonra ölür.
   - Keycloak istemci sınırının realm'in SSO sınırını aşmasını reddeder; beni hatırla açıkken sınır beni hatırla süresidir (30 gün). İstemci sınırını realm'in SSO sınırına eşit tutmak bizim tercihimizdir; ikisi aynı değişiklikte değişir.
4. **Yürürlük.**
   - Geçiş planındaki "en geç 8 saatte biter" ve "`ssoSessionMaxLifespan` 28800" bu ekle 12 saat ve 43200 olur.
   - Panel tarafı (`max_age` 43200) main'dedir. Keycloak tarafı sonraki Keycloak yayınıyla canlıya çıkar.
   - İki yayın arasında panel 8. saatte kendiliğinden girişe gider; döngü olmaz.

**Sapmalar.**
1. **Arka plan istekleri boşta süreyi yeniler.**
   - Bazı ekranlar kullanıcı bir şey yapmadan token yeniler:
     - Panel görünür sekmede 5 dakikada bir okur.
     - Kapı ekranı, toplantının canlı görünümü ve harita bölgeleri 5 saniyede bir sorgular.
     - SkyNotify'ın rol eşitlemesi görünür sekmede 5 dakikada bir yeniler.
   - Keycloak her yenilemede SSO oturumunun boşta sayacını sıfırlar. Sayaç ortak SSO oturumundadır. Görünür bir panel sekmesi, kimse kullanmasa da, o tarayıcıdaki bütün SKY LAB uygulamalarının oturumunu 12 saate kadar parolasız açık tutar.
   - Sektörde boşta süre kullanıcının etkinliğiyle ölçülür, otomatik isteklerle değil (OWASP Session Management Cheat Sheet). Microsoft 365'in boşta oturum çıkışı da tarayıcıdaki kullanıcı etkinliğine bakar.
   - Kapanış: panelin sunucu oturumu (geçiş planının son adımı) son kullanıcı etkinliğini tutar. 30 dakika etkinlik yoksa arka plan isteği için token yenilemez ve oturumu bitirir. SkyNotify'ın arayüzü aynı kuralı uygular. Etkinlik boyunca açık kalan Kapı ekranının bu kurala nasıl gireceği o adımda kararlaştırılır.
   - Sahipleri: panel ekibi ve SkyNotify.
2. **Boşta süre dolunca yeniden giriş sessiz olabilir.**
   - Panel kendi oturumunu bitirip `/login`'e gitse de Keycloak SSO oturumu yaşıyorsa `max_age=43200` ile parola sormadan giriş yapar. SSO oturumu beni hatırla oturumu olabilir ya da başka bir sekme onu canlı tutuyor olabilir.
   - Kapanış: boşta süre dolduktan sonraki giriş `prompt=login` gönderir (ya da `max_age`'i son etkinlikten beri geçen saniyeyle). Sahibi panel ekibi.
3. **Beni hatırla oturumu AAL2 süresinde değildir.**
   - 7 gün boşta ve 30 gün üst sınır AAL1 düzeyidir: NIST AAL1 30 gün, ASVS 3.3.2 L1 30 gün.
   - Panelde 12 saatlik üst sınır beni hatırla oturumunda da tutar; 30 dakikalık boşta süre tutmaz (sapma 1 ve 2'nin kapanışları kapatır).
   - Microsoft'ta karşılığı "Oturum açık kalsın?" (KMSI) ve kalıcı tarayıcı oturumudur. Entra'da yöneticiler için Koşullu Erişim'in oturum denetimleri (oturum açma sıklığı, kalıcı olmayan tarayıcı oturumu) bunu kapatır.
   - Beni hatırla süreleri bu kararla bilerek aynen kalır; kalıcı oturumu kişi her girişte kendisi seçer (YTÜ girişinde "oturum açık kalsın" sorusu).

Kaynaklar:
- NIST SP 800-63B-3, AAL2 yeniden kimlik doğrulama: https://pages.nist.gov/800-63-3/sp800-63b.html#aal2reauth
- NIST SP 800-63B-4: https://pages.nist.gov/800-63-4/sp800-63b.html
- OWASP ASVS 4.0.3, V3.3 Session Termination: https://github.com/OWASP/ASVS/tree/v4.0.3
- OWASP Session Management Cheat Sheet, Session Expiration: https://cheatsheetseries.owasp.org/cheatsheets/Session_Management_Cheat_Sheet.html
- Microsoft 365, Idle session timeout: https://learn.microsoft.com/en-us/microsoft-365/admin/manage/idle-session-timeout-web-apps
- Microsoft Entra, Conditional Access session lifetime: https://learn.microsoft.com/en-us/entra/identity/conditional-access/concept-session-lifetime

## Ek (2026-12-22): panelin sunucusu SkyNotify API'si için de token alır

Bu ADR panelin çağırdığı üç API'yi sayıyordu: core, Forms ve CMS. SkyNotify'ın yönetim ekranları panele modül olarak geldiği için ([ADR-0108](0108-the-admin-panel-is-a-shell-that-loads-product-admin-modules-at-runtime-with-module-federation.md)) dördüncüsü SkyNotify API'sidir.

- Kural değişmez: her API'ye ayrı token kesilir ve her API yalnız kendi token'ını görür. SkyNotify'ın token'ı da panelin sunucusunda kalır; ne tarayıcıya ne modüle verilir.
- `admin` token'ı büyümez: `aud`'u ve rolleri yukarıdaki gibi kalır. SkyNotify'ın audience'ı ve kişinin SkyNotify rolleri, istemcinin isteğe bağlı kapsamlarıdır; panelin sunucusu onları yalnız SkyNotify için yaptığı exchange isteğinde adıyla ister.
- Panelin sunucusu SkyNotify'a da yalnız bilinen yolları iletir.
