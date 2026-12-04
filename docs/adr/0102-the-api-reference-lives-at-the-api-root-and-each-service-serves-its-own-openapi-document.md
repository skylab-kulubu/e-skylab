---
status: accepted
---

# API belgesi `api.yildizskylab.com`'un kökünde Scalar ile gösterilir; her servis kendi OpenAPI belgesini kendi ikilisinden sunar, sayfa kopya tutmaz

SKY LAB'ın dışarıdan çağrılabilen uçlarının ortak bir belge sayfası yok. SkyNotify kendi belgesini kendi altında (`/api/skynotify/docs`) sunuyor; bu belgede işlemlerin `operationId`'si ve güvenlik şeması yok, takip ve abonelikten çıkış uçları ayrı, elle yazılmış dosyalarda kalıyor. core'un hiç OpenAPI belgesi yok. Forms'un belgesi yalnız geliştirme ortamında açılıyor. ADR-0101 servisler arası uçları `/v1`'e taşıdı ve bunların "Uygulama izni" işaretiyle belgelenmesini istedi; bunun için bir belge sayfası ve belgelerin uyduğu ortak bir sözleşme gerekiyor.

Karar (Yusuf, 2026-12-03): belge sayfası `api.yildizskylab.com`'un kökünde durur, araç Scalar'dır; her servis belgesini kendisi sunar.

## Karar

1. **Sayfa `api.yildizskylab.com/`'dadır** (sandbox'ta `sandbox-api.yildizskylab.com/`). Araç Scalar'ın açık kaynak API başvuru bileşenidir (MIT); tam sürümü sabitlenir ve paketi imaja kopyalanır. Swagger UI kullanılmaz. Arayüz metinleri Türkçedir. Görünüm SKY LAB markasının renk ve yazı tiplerini kullanır.
2. **Sayfa dışarıya istek atmaz.** Scalar'ın telemetrisi, yapay zekâ asistanı ve istek vekili kapalıdır; paket, yazı tipleri ve logo sayfanın kendi kökeninden gelir. Sayfanın konuştuğu tek dış adres Keycloak'tır (karar 9).
3. **Kapsam: dışarıdan çağrılabilen bütün uçlar.** Bugün bunlar core (`/v1`) ve SkyNotify'dır (`/api/skynotify/v1`). Servisler arası uçlar da görünür, "Uygulama izni (yalnız servis hesabı)" işaretiyle (ADR-0101 karar 3). Görünmeyen tek uç Prometheus'un okuduğu `/v1/metrics`'tir.
   - Forms ve inscribed: sahibi belgeyi production'da sunmaya karar verirse sayfaya bir kaynak olarak eklenir; o güne kadar sayfada yoktur.
   - Ürünlerin kendi arka yüzleri (Hesap Merkezi, yönetim paneli ve SkyMail web arayüzünün `/api` uçları; ADR-0058) kapsam dışıdır: oturum çerezli çalışır, yalnız kendi ön yüzü çağırır, dışarıdan çağıran için sözleşme değildir.
   - SkyMail backend'in dış adresi yoktur (yalnız SkyMail web arayüzü iç ağdan çağırır); kapsam dışıdır.
   - Keycloak'ın uçları Keycloak'ın kendi belgesindedir; sayfada yalnız giriş anlatılır ve OpenID discovery adresi verilir.
   - Etkinlik uygulamaları (ADR-0057) şimdilik dışarıdadır; sahibi belge yayınlarsa kaynak olarak eklenir.
4. **Her servis OpenAPI belgesini kendi ikilisinden, herkese açık ve kimliksiz bir uçtan sunar.** core `GET /v1/openapi.json`, SkyNotify `GET /api/skynotify/docs/openapi.json`. Sayfa bu uçları çalışma anında okur ve belgenin kopyasını tutmaz. Böylece sayfadaki belge, o anda çalışan konteynerin belgesidir; servis yayını ile sayfa yayını birbirini beklemez.
5. **Belge koddan üretilir ve depoya işlenir.** Go servislerinde araç swaggo/swag v2'dir (OpenAPI 3.1 çıktısı); SkyNotify bugün böyle çalışıyor. CI belgeyi yeniden üretir; depodakiyle fark varsa kırmızıdır.
6. **Her servis ayrı bir belgedir.** Sayfada servis seçici vardır (Scalar'ın kaynak listesi). Bütün servisleri tek belgede birleştiren görünüm bu sürümde yoktur: birleştirme ayrı bir derleme adımı ve yeni bir kayma noktası demektir. Şema adları belgenin içinde tekil olduğu sürece servis öneki gerekmez.
7. **Belge sözleşmesi.** Bizim servislerimizin belgeleri şunlara uyar. CI kapısı (karar 8) her maddenin makinece sınanabilen kısmını denetler; etiketin Türkçe olması ve `operationId`'nin fiil ve nesne olması makinece güvenilir sınanamaz, incelemede bakılır; gizli listeyi ve OAuth adreslerini servisin kendi testleri denetler:
   1. `openapi: 3.1.x`.
   2. Her işlemin bir `operationId`'si vardır; servis içinde tekildir, `camelCase` fiil ve nesnedir (`listEvents`, `resolveMembers`). Değiştirmek kırılan değişiklik sayılır, çünkü istemci üreticileri buna bağlanır.
   3. `components.securitySchemes`'te iki şema vardır: `keycloak` (OAuth 2.0 authorization code, kişi girişi) ve `keycloakApp` (OAuth 2.0 client credentials, Uygulama izni). Kapsam adı, istenen Keycloak client rolüdür (örneğin `members:read`).
   4. Her işlemde `security` açıkça yazılır: kişi uçları `keycloak`, servisler arası uçlar `keycloakApp` ve rolü, herkese açık uçlar boş liste.
   5. `keycloakApp` kullanan işlem "Uygulama izni (yalnız servis hesabı)" işaretini (`x-badges`) ve açıklamasında "Kişinin token'ı rolü taşısa da 403 alır" cümlesini taşır.
   6. Her işlemin en az bir etiketi vardır; her etiket kökteki `tags` listesinde açıklamasıyla tanımlıdır. Etiketler Türkçedir ve servisin kendi alan adlarını kullanır.
   7. Belgede `/metrics` ya da `/internal` parçası içeren yol yoktur. Belgede görünmeyecek her rota kodda tek bir listede adıyla durur.
   8. `servers` göreli yazılır (`/v1`, `/api/skynotify/v1`); belge hangi adresten okunduysa ona çözülür, production ve sandbox aynı belgeyi kullanır. OAuth adresleri servis başlarken token doğrulamada zaten kullandığı issuer'dan doldurulur; yeni ortam değişkeni eklenmez.
   9. Hata gövdesi tek şemayla, RFC 9457 `Problem` ile anlatılır: JSON gövdeli her hata yanıtı `application/problem+json` ve `components.schemas.Problem`'dır. Gövdesiz hata yanıtı ve tarayıcıya dönen HTML sayfa bunun dışındadır.
8. **CI kapısı ortak bir eylemdir.** Kurallar ve eylem bu depodadır (`.github/actions/openapi-gate`, `tools/openapi`); servisler olay sözleşmesi eylemi gibi (ADR-0071 eki 2026-12-04) bu deponun main'indeki bir commit'in tam SHA'sına sabitleyerek çağırır, kural kopyası tutmaz. Adımlar:
   - Belgeyi yeniden üret ve karşılaştır: fark kırmızıdır.
   - Redocly CLI ile geçerlilik ve karar 7'nin kuralları: hata kırmızıdır.
   - Kırılan değişiklik (`oasdiff breaking`, PR'ın belgesi ile hedef dalınki): uyarıdır, kırmızı değildir; bulgular iş özetine ve PR'a yazılır.
   - **Rota kapsama** servisin kendi Go testidir: servisin kayıtlı her rotası belgede ya da gizli listededir. Belgesiz yeni uç birleşemez. Belgeyi parça parça yazan servis geçiş süresince bir bekleyen liste tutar; liste yalnız küçülebilir.
9. **Sayfadan deneme ("Dene") kişinin kendi token'ıyla yapılır.** Keycloak'ta her iki realm'de public `api-docs` istemcisi açılır: yalnız authorization code akışı, PKCE `S256` zorunlu, yönlendirme adresi yalnız belge sayfası. Token core ve SkyNotify'ın audience'ını ve kişinin bu iki istemcideki rollerini taşır; yeni hak doğmaz. Uygulama izni isteyen uçlar sayfadan denenemez: sayfa sır tutmaz ve kişinin token'ı bu uçlarda `403` alır (ADR-0101). Yönetici token'ı isteyen uçlar (ADR-0058, ADR-0059) da sayfadan denenemez; belgede bu not yazılır, sayfa için ayrı yetki açılmaz.
10. **Sayfa bu depodadır, ayrı bir depo açılmaz.** e-skylab platformun geliştirici portalı olur: olay kataloğunun (`docs/events`, ADR-0071 eki) yanında API kataloğu durur.
    - `docs/api/`: API kataloğu. Hangi servisin belgesinin hangi adresten okunduğu (sayfanın kaynak listesi) ve sözleşmenin okunur anlatımı. `docs/events` gibi insanın ve denetleyicinin okuduğu sözleşmedir.
    - `apps/api-docs/`: sayfanın kendisi. Scalar paketi, yapılandırma, tema, nginx ayarı, Dockerfile ve testler; kaynak listesini `docs/api/`'den alır. Derlenip imaj çıkan, kendi kilit dosyası olan kod `docs/`'a girmez; ayrı üst dizinde durur ki belge PR'ları imaj derlemesini, sayfa PR'ları belge denetimlerini tetiklemesin (`tools/asyncapi` gibi).
    - İmaj bu depodan derlenir, küçük bir statik nginx konteyneridir ve ayrı bir Dokploy uygulaması olarak (production ve sandbox) yayımlanır. Kenarda yalnız `api.yildizskylab.com` üzerinde `Path(/)` ya da `PathPrefix(/belge/)` ona gider; core `/v1`'i, servisler `/api/<ad>`'ı tutmaya devam eder. Güvenlik başlıkları ve içerik güvenlik politikası `apps/api-docs/`'ta yazılıdır.
    - Bu, depo README'sindeki "uygulama kodu ve Docker imajı bu depoya girmez" kuralının tek istisnasıdır: geliştirici portalının kendisi.

## Consequences

- **core** `GET /v1/openapi.json` ucunu, belge üretim zincirini ve rota kapsama testini kazanır. Uçlar parça parça belgelenir; geçişte belgelenmemiş rotalar bekleyen listededir ve sayfada görünmez.
- **SkyNotify**'ın belgesi sözleşmeye uydurulur: `operationId`, iki güvenlik şeması, göreli `servers`; takip ve abonelikten çıkış uçlarının elle yazılmış belgeleri sunulan belgeye katılır. SkyNotify'ın kendi belge sayfası, kökteki sayfa production'a çıkınca oraya yönlenir; `/api/skynotify/docs/openapi.json` kalır.
- **ADR-0101 karar 3** bu sayfa ve karar 7.5'teki işaretle uygulanır.
- **Keycloak** reconcile kodu `api-docs` istemcisini iki realm'de yazar. Token boyutu ADR-0058'deki sınıra karşı ölçülür.
- **Yayın sırası:** önce servislerin `/v1` uçları (ADR-0101), sonra servislerin belge düzeltmeleri ve `api-docs` istemcisi, en son sayfa; sayfa önce sandbox'a çıkar.
- **Forms ve inscribed** için bir şey değişmez; belge yayınlamak sahibinin kararıdır.
- **Bu depo** ilk kez bir imaj üretir; README'deki "bu depoya ne girer" listesi ve depo kataloğu buna göre değişir. Sayfanın yayını, olay kataloğu ve ADR'lerle aynı PR akışından geçer.
- **CONTEXT.md:** yeni terim API reference.

## Endüstri uygulamasıyla karşılaştırma

Karşılaştırılan: Microsoft Graph API reference ve Graph Explorer, Azure REST API belgeleri, ASP.NET Core ve FastAPI'nin belge sunma biçimi, OpenAPI 3.1, Redocly ve Spectral lint kuralları, oasdiff.

**Uyanlar:**
- OpenAPI 3.1; belge servisle birlikte, servisin kendi ikilisinden sunulur (ASP.NET Core `MapOpenApi`, FastAPI `/openapi.json`).
- Belge koddan üretilir; CI yeniden üretip farkı yakalar, lint kurallarıyla denetler ve kırılan değişikliği raporlar.
- Her uçta izin türü yazılır: kişi adına ya da uygulama adına (Graph başvuru sayfalarındaki izin tablosu).
- Sayfadan deneme ayrı bir public istemciyle ve kişinin kendi izinleriyle yapılır (Graph Explorer); PKCE `S256`.

**Sapmalar:**
1. **Tek birleşik belge yoktur, servis seçici vardır.** Graph tek belgedir; Azure REST servis başına ayrıdır. Sebep: birleştirme adımı yeni bir kayma noktası olur.
2. **Kırılan değişiklik uyarıdır, engel değildir.** Dış SLA'lı tüketici yoktur; değişiklik PR'da görünür kalır.
3. **İzinler OAuth scope değil, Keycloak client rolüdür** (`resource_access`); belgede kapsam adı olarak rol yazılır (ADR-0101 sapma 1).
4. **swag v2 henüz sürüm adayıdır.** SkyNotify zaten kullanıyor; kararlı sürüm çıkınca geçilir.

## Considered Options

- **Swagger UI, Redoc ve RapiDoc:** dördü aynı belgelerle ekran görüntüsü alınarak karşılaştırıldı; Scalar seçildi (Yusuf, 2026-12-03). Redoc'un açık kaynak sürümünde sayfadan istek deneme yoktur.
- **Belgeyi CI'da üretip sayfanın deposuna kopyalamak:** sayfa ile servis ayrı zamanlarda yayımlandığında sayfa eski belgeyi gösterir.
- **Sayfa için ayrı bir depo açmak:** sayfa, kaynak listesi ve sözleşme üç yere dağılır; olay kataloğu zaten bu depoda, API kataloğu yanında durunca geliştirici tek yere bakar. Bedeli: bu depo ilk kez imaj üretir.
- **Sayfayı core'un içinden sunmak:** sayfa her core yayınına bağlanır, core başka servislerin belgesini taşır ve core'a ön yüz paketi girer.
- **core'u huma ya da spec-önce bir üreticiyle (ogen, oapi-codegen) yeniden yazmak:** belge ile kod arasındaki kayma sıfıra iner, ama yaklaşık 390 handler yeniden yazılır. swag'ın açıklama yorumları davranışı değiştirmez; kayma rota kapsama testi ve yeniden üret-karşılaştır ile kapanır.
- **Bütün servisleri tek belgede birleştirmek:** sapma 1.
- **Kuralları her servis deposunda kopya olarak tutmak:** kopyalar zamanla ayrışır; olay sözleşmesi eylemiyle aynı biçimde tek yerde durur.

## Kaynaklar

- Scalar API Reference: https://github.com/scalar/scalar
- OpenAPI Specification 3.1: https://spec.openapis.org/oas/v3.1.0
- RFC 9457, Problem Details for HTTP APIs: https://www.rfc-editor.org/rfc/rfc9457
- RFC 7636, PKCE: https://www.rfc-editor.org/rfc/rfc7636
- Redocly CLI lint: https://redocly.com/docs/cli/commands/lint
- oasdiff: https://github.com/oasdiff/oasdiff
- swaggo/swag: https://github.com/swaggo/swag
- ASP.NET Core OpenAPI belgeleri: https://learn.microsoft.com/en-us/aspnet/core/fundamentals/openapi/overview
- Microsoft Graph Explorer: https://learn.microsoft.com/en-us/graph/graph-explorer/graph-explorer-overview
- ADR-0016 (iç trafik Docker DNS), ADR-0057 (etkinlik uygulamaları), ADR-0058 ve ADR-0059 (yönetici token'ı, Microsoft yetki modeli), ADR-0071 (olay sözleşmesi eylemi), ADR-0101 (servisler arası uçlar `/v1`'de).

## Ek (2026-12-05): core'un gizli listesinde `GET /`

Karar 3 görünmeyen tek ucun `/v1/metrics` olduğunu söyler. core'un gizli listesinde (karar 7.7) ikinci bir rota vardır: `GET /`.

- `api.yildizskylab.com/` kenarda belge sayfasına gider (karar 10); core'a ulaşmaz.
- `skyl.app`'in çıplak kökü kısa bağlantı vekilinden core'a `/` olarak gelir; core tarayıcıyı kulüp sitesine yönlendirir, başka istemciye 404 problemi döner.

Bu rota bir API ucu değil, kısa bağlantı alanının girişidir; belgede görünmesi okuyanı yanıltır. Gizli liste iki rotadır: `/v1/metrics` ve `/`. Karar 7.7'deki kural (yolda `/metrics` ya da `/internal` yok, gizli rotalar kodda tek listede) değişmez.
