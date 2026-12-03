---
status: accepted
---

# Servisler arası uçlar `/internal` altında değil, normal `/v1` uçlarıdır; onları çağıran servis hesabının client rolü korur, kişinin token'ı rolü taşısa da reddedilir

Bir servisin yalnız başka bir servise açtığı uçlar bugüne kadar `/internal/v1/...` önekinde duruyordu. core'da beş tane var: takip uygunluğu, seçilen alıcıların çözümü, kişinin ekipleri, üye çözümü ve YK listesi (ADR-0067, ADR-0072, ADR-0074, ADR-0075, ADR-0100). SkyNotify'da iki tane var: hesap silme komutu (ADR-0051) ve takibin geri alınması (ADR-0074). Bu uçlar kenarda kapalıydı, servis de yönlendirilmiş isteği reddediyordu; ardından servis hesabının token'ı ve client rolü aranıyordu. API belge sayfasında görünmüyorlardı.

Çağıranı tanıtan zaten token'dır. Ağ konumu ikinci bir kural ve belgelenmeyen ikinci bir yüzey demekti: her serviste ayrı bir önek koruması, kenarda ayrı bir kural, belge sayfasının dışında kalan uçlar. Microsoft Graph aynı ihtiyacı başka türlü çözer: kişi adına çalışan uçlarla uygulama adına çalışan uçlar aynı host'ta, aynı belgede durur; aradaki fark izin türüdür (delegated ya da application). Karar (Yusuf, 2026-12-03): SKY LAB bu kalıba geçer.

## Karar

1. **Servisler arası uç normal bir `/v1` ucudur.** Yeni uçta `/internal` öneki kullanılmaz. Yol adı core'un mevcut kalıbına uyar: işlem bir alt kaynak olarak eğik çizgiyle yazılır (`/v1/audiences/resolve`, `/v1/consents/lookup` gibi), iki noktayla değil. Yolun hiçbir parçası `internal` değildir.
2. **Uç uygulama izniyle korunur.** Uç yalnız bir servis hesabının token'ını kabul eder (client credentials akışı; token'daki `client_id` claim'i `azp`'ye eşittir) ve çağıranın kendi client rolünü arar. Kişinin token'ı aynı rolü taşısa da `403` alır. Rol, servis hesabına doğrudan verilir; hiçbir gruba, bileşik role ya da varsayılan role girmez. Bu, Microsoft Graph'taki application permission'ın karşılığıdır.
3. **Uç API belge sayfasında görünür.** Her uç "Uygulama izni" işaretiyle, istenen rolle ve "kişinin token'ı reddedilir" notuyla belgelenir (Graph başvuru sayfasındaki "Permissions: Application" satırı gibi). SkyNotify'da güvenlik şeması OAuth 2.0 client credentials olarak yazılır.
4. **Yeni yollar.** Roller değişmez.

   | Servis | Eski yol | Yeni yol | Rol |
   | --- | --- | --- | --- |
   | core | `POST /internal/v1/communication-preferences/tracking:resolve` | `POST /v1/communication-preferences/tracking/resolve` | `communication-preferences:read` |
   | core | `POST /internal/v1/audiences/recipients:resolve` | `POST /v1/audiences/recipients/resolve` | `audience:read` |
   | core | `GET /internal/v1/users/{sub}/teams` | `GET /v1/users/{sub}/teams` | `audience:read`, ya da `users:read` ve ürün Forms |
   | core | `POST /internal/v1/members:resolve` | `POST /v1/members/resolve` | `members:read` |
   | core | `GET /internal/v1/members/yk` | `GET /v1/members/yk` | `members:read` |
   | SkyNotify | `PUT /internal/v1/account-erasures/{request_id}` | `PUT /v1/account-erasures/{request_id}` | `skynotify:account:erase`, `azp=core-erasure` |
   | SkyNotify | `PUT /internal/v1/tracking-withdrawals/{sub}` | `PUT /v1/tracking-withdrawals/{sub}` | `skynotify:tracking:withdraw`, `azp=core` |

5. **Çağrı yine Docker DNS üzerinden yapılır** (ADR-0016 aynen). Çağıranların ortam değişkenleri değişmez, yalnız yol değişir.
6. **Geçiş tek adımdır, takma ad yoktur.** Eski `/internal` yolları yeni yollar geldiği sürümde kalkar; eski yol için takma ad ve kullanım sayacı tutulmaz. core ve SkyNotify, birbirinin yeni yolunu çağıran sürümleriyle aynı yayında production'a çıkar. Yayın süresince (en çok 10 dakika) bu uçlara yapılan çağrıların başarısız olması kabul edilir; başarısız çağrı, çağıranın bugünkü hata davranışıyla ele alınır.
7. **İstisnalar.**
   - Prometheus'un okuduğu `/v1/metrics` içeride kalır; kenarda kapalıdır ve yalnız konteynerin içinden okunur.
   - Forms'un iç uçları (silme komutu ve core'un form okuma uçları) Forms'un sahibinin kararıdır. core onları `/internal` yolundan çağırmaya devam eder; Forms taşınmak isterse aynı kurallar geçerli olur.
   - inscribed'ın silme ucu yazılırsa ADR-0051'deki yolu kullanır, ta ki sahibi taşıyana kadar.
8. **Keycloak'ta yeni rol yoktur.** Rol açıklamalarındaki yollar yeni yollarla değişir.

## Consequences

- **ADR-0016** aynen geçerlidir: çağrı kenardan geçmez. Değişen, uçların kenardan da erişilebilir olması ve token'ın tek koruma olmasıdır.
- **ADR-0051:** silme komutunun yolu servise göre değişir. SkyNotify `/v1/account-erasures/{request_id}`, Forms ve inscribed `/internal/v1/account-erasures/{request_id}`. Gövde, token, rol, engel kapısı ve sonuç aynen.
- **ADR-0067, ADR-0072, ADR-0074, ADR-0075, ADR-0100:** bu ADR'lerin andığı uçların yolları karar 4'teki gibi değişir; davranış ve roller aynen.
- **Token'sız istek gövdesi okunmadan `401` alır.** Doğrulama (`400`) ve bağımlılık hatası (`503`) yalnız kimliği doğrulanmış çağırana döner. Her uçta çağıran istemci başına bir istek bütçesi vardır.
- **Kayıt sırası.** core'da yeni yollar Group overage ve kullanıcı eşitlemesinden önce kaydedilir (servis hesabında ikisi de yoktur). SkyNotify'da yeni yollar `/v1` grubunun kişi erişim zincirinden önce kaydedilir.
- **İç rota kalmaz.** core'da ve SkyNotify'da iç rota kaydı, önek koruması ve önek sabiti aynı değişiklikte kalkar. Kenardaki `/internal` kuralı Forms'un uçları için kalır.
- **Birlikte yayın.** core ve SkyNotify'ın değişiklikleri aynı yayında çıkar; biri tek başına yayımlanırsa öbürüne yaptığı çağrılar yeni sürüm gelene kadar başarısız olur. Geri alma da ikisi birlikte yapılır.
- **Yayın sihirbazları** yeni bir konteynerin canlı olduğunu yeni yola dışarıdan token'sız istek atıp `401` görerek denetleyebilir.
- **CONTEXT.md:** yeni terim Application permission; Client role buna göre değişir.

## Endüstri uygulamasıyla karşılaştırma

Karşılaştırılan: Microsoft Graph ve Microsoft Entra ID, Google'ın zero trust modeli (BeyondCorp, BeyondProd), Google API Improvement Proposals.

**Uyanlar:**
- Uygulamaya özgü token ve uygulama rolü kullanılır; çağıran kendi kimliğiyle gelir (Graph application permission, client credentials akışı).
- Uygulama izni isteyen uç, kişi adına alınmış token'ı reddeder (Entra'da app-only token ile delegated token ayrımı).
- Kişi adına ve uygulama adına çalışan uçlar aynı host'ta durur ve aynı başvuru sayfasında, izin tablosuyla belgelenir (Graph API reference).
- Çözümleme uçları Graph'taki `directoryObjects/getByIds` eyleminin karşılığıdır: kimlik listesi gider, nesneler döner.
- Ağ konumu güven kaynağı sayılmaz; her istek kimliğiyle ve yetkisiyle doğrulanır (Google BeyondCorp ve BeyondProd).

**Sapmalar:**
1. **Roller `roles` claim'inde değil,** Keycloak'ın `resource_access.<client>.roles` alanındadır.
2. **Uygulama token'ı `idtyp=app` claim'iyle ya da `scp` yokluğuyla değil,** `client_id` claim'iyle tanınır; Keycloak `idtyp` yazmaz.
3. **Yol biçimi bir alt kaynaktır** (`/resolve`). Graph'ta OData eylemi, Google AIP-136'da özel yöntem (`:resolve`) kullanılır; core'daki mevcut uçlar eğik çizgi kalıbındadır.
4. **Servisler birbirini public host yerine Docker DNS üzerinden çağırır** (ADR-0016); Graph'ı çağıran uygulama public uç noktasına gider.
5. **İş yükü kimlikleri için Conditional Access yoktur.** Entra servis hesabının token alabileceği IP aralığını ve konumu sınırlayabilir; bunu bilerek kurmuyoruz.
6. **Servisler arası karşılıklı TLS ve iş yükü kimliği yoktur.** BeyondProd servis kimliğini bağlantı düzeyinde de kanıtlar; burada çağıranın kimliği yalnız OAuth token'ıdır.

## Considered Options

- **Uçları `/internal`'da bırakıp yalnız belgelemek:** iki koruma kuralı ve iki belge yüzeyi kalır; ağ konumuna güvenen kural sürer.
- **Google biçimi `/v1/members:resolve`:** core'daki mevcut uçlarla tutarsız olur; ad biçimi bir depoda tek kalmalı.
- **Servisleri public host üzerinden çağırmak:** her çağrıya kenar atlaması ve ortam değişkeni değişikliği ekler; kazancı yok.
- **Eski yolu takma adla bir süre tutmak** (yeni çağıran production'a çıkıp eski yolun sayacı 7 gün 0 kalana dek): yayınlar sırayla ve tek tek geri alınabilirdi, ama üç ayrı yayın ve bir temizlik adımı gerekirdi. Birlikte yayında en çok 10 dakikalık kesinti kabul edildi.
- **Forms'un uçlarını da birlikte taşımak:** Forms'un sahibinin kararıdır; core yolu ayarla değiştirmeye hazırdır.

## Kaynaklar

- Microsoft Graph, permissions overview (delegated ve application izinleri): https://learn.microsoft.com/en-us/graph/permissions-overview
- Microsoft Graph, get access without a user (client credentials): https://learn.microsoft.com/en-us/graph/auth-v2-service
- Microsoft Entra, access token claims (`idtyp`, `roles`): https://learn.microsoft.com/en-us/entra/identity-platform/access-token-claims-reference
- Microsoft Entra, app roles: https://learn.microsoft.com/en-us/entra/identity-platform/howto-add-app-roles-in-apps
- Microsoft Graph, directoryObject: getByIds: https://learn.microsoft.com/en-us/graph/api/directoryobject-getbyids
- Microsoft Entra, Conditional Access for workload identities: https://learn.microsoft.com/en-us/entra/identity/conditional-access/workload-identity
- Google, BeyondCorp: https://cloud.google.com/beyondcorp
- Google, BeyondProd: https://cloud.google.com/docs/security/beyondprod
- Google AIP-136, custom methods: https://google.aip.dev/136
- ADR-0016 (iç trafik Docker DNS), ADR-0051 (hesap silme), ADR-0059 (Microsoft yetki modeli), ADR-0067, ADR-0072, ADR-0074, ADR-0075, ADR-0100.
