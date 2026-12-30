# Olay kataloğu (RabbitMQ)

Servisler arası olayların dizini ([ADR-0071](../adr/0071-cross-service-events-go-through-rabbitmq-and-core-orchestrates.md); katalog ve zarf kuralı: [ADR-0071](../adr/0071-cross-service-events-go-through-rabbitmq-and-core-orchestrates.md)
eki 2026-12-04). Sözleşmenin kendisi makinece okunur AsyncAPI 3.0 belgeleridir
ve **olayı yayımlayanın deposunda** durur; bu sayfa onları ve broker
topolojisini bir arada gösterir.

## Nerede ne var

| Exchange | Yayıncı (sahip) | Üretici sözleşmesi | Tüketici kuyrukları |
| --- | --- | --- | --- |
| `keycloak.events` | Keycloak, `keycloak-to-rabbitmq` sağlayıcısı | [`e-skylab-keycloak/rabbitmq-provider/asyncapi.json`](https://github.com/skylab-kulubu/e-skylab-keycloak/blob/main/rabbitmq-provider/asyncapi.json) | `core.keycloak` |
| `forms.events` | Forms | [`forms.asyncapi.json`](forms.asyncapi.json) — Forms'un deposuna taşınana kadar burada | `core.forms` |
| `core.events` | core | [`core-backend/asyncapi.json`](https://github.com/skylab-kulubu/core-backend/blob/main/asyncapi.json) (`sendMemberEvents`) | `skymail.core`, `skynotify.core` |
| `skymail.commands` (direct) | SkyMail | [`skymail-backend/asyncapi.json`](https://github.com/skylab-kulubu/skymail-backend/blob/main/asyncapi.json) (`sendAliasCommands`) | `skymail.exchange` (Exchange işçisi; [ADR-0104](../adr/0104-skymail-alias-commands-go-to-an-exchange-worker-over-rabbitmq-as-claim-checks-with-least-privilege.md): komut adres taşımaz) |
| `skymail.events` | SkyMail'in Exchange işçisi | [`skymail-backend/exchange-worker/asyncapi.json`](https://github.com/skylab-kulubu/skymail-backend/blob/main/exchange-worker/asyncapi.json) (`sendAliasResults`) | `skymail.alias` |

Tüketici de okuduğunu kendi belgesinde `receive` olarak yazar:
[`core-backend/asyncapi.json`](https://github.com/skylab-kulubu/core-backend/blob/main/asyncapi.json)
(`core.keycloak`, `core.forms`),
[`skynotify-backend/asyncapi.json`](https://github.com/skylab-kulubu/skynotify-backend/blob/main/asyncapi.json)
(`skynotify.core`),
[`skymail-backend/asyncapi.json`](https://github.com/skylab-kulubu/skymail-backend/blob/main/asyncapi.json)
(`skymail.core`, `skymail.alias`),
[`skymail-backend/exchange-worker/asyncapi.json`](https://github.com/skylab-kulubu/skymail-backend/blob/main/exchange-worker/asyncapi.json)
(`skymail.exchange`). SkyMail'in iki belgesi aynı depodadır; çifti o deponun
CI'ı iki yönde denetler. Tüketicinin şeması yalnız okuduğu
alanlardır; bilmediği alanı yok sayar (tolerant reader).

## Topoloji (vhost `skylab`)

Kaynak dosya ops'un `topology.json`'udur; servisler hiçbir şey kurmaz ([ADR-0071](../adr/0071-cross-service-events-go-through-rabbitmq-and-core-orchestrates.md)).

| Nesne | Tür | Ne yapar |
| --- | --- | --- |
| `keycloak.events`, `forms.events`, `core.events`, `skymail.events`, `skynotify.events` | topic exchange, durable | Yönlendirme anahtarı olay türünün `com.yildizskylab.` öneksiz hâlidir. Keycloak kendi `KK.EVENT.…` biçimini kullanır. |
| `unrouted` | fanout exchange + quorum kuyruk (1 gün, en çok 10000) | `*.events` exchange'lerinin alternate exchange'i (policy `events`): hiçbir bağa uymayan mesaj buraya düşer, izleme uyarır |
| `core.keycloak`, `core.forms`, `core.erasure`, `forms.core` | quorum kuyruk | Teslim sınırı 5, at-least-once dead-letter, `reject-publish`, en çok 50000 (policy `consumers` ve kuyruk argümanları) |
| `dlx` | direct exchange | Ölü mektup exchange'i: her tüketici kuyruğu kendi adıyla `<kuyruk>.dlq`'ya bağlı |
| `core.keycloak.dlq`, `core.forms.dlq`, `core.erasure.dlq`, `forms.core.dlq` | quorum kuyruk (14 gün, en çok 10000) | Geri alma ops'ta (shovel). Tekrarı tüketici eler. |
| `core.retry`, `forms.retry` | direct exchange | Bekleme süresi dolunca kopya aynı exchange üzerinden ana kuyruğa döner. [Gecikmeli yeniden denemede](../adr/0071-cross-service-events-go-through-rabbitmq-and-core-orchestrates.md) kopya olayın gövdesini, kimliğini ve `cloudEvents_*` başlıklarını korur, `skylab-retry-count` ve `skylab-retry-routing-key` ekler. |
| `core.keycloak`, `core.forms`, `core.erasure` ve `forms.core` için `.retry.10s`, `.retry.1m`, `.retry.10m`, `.retry.1h` | quorum kuyruk, tüketicisiz | Süreyi `x-message-ttl` belirler. `forms.core` için `forms.retry`, diğer üçü için `core.retry` kullanılır. Her kuyrukta at-least-once, `reject-publish`, en çok 50000 mesaj (policy `retries`). Dördüncü beklemeden sonraki hata DLQ'ya gider. |
| `KK.EVENT.ADMIN.<realm>.SUCCESS.GROUP_MEMBERSHIP.*` → `core.keycloak` | bağ | Keycloak `GROUP_MEMBERSHIP` ([ADR-0071](../adr/0071-cross-service-events-go-through-rabbitmq-and-core-orchestrates.md)'in core.events eki): `resourcePath` ve `subject` `users/<id>/groups/<id>`; bağ ops topolojisiyle sağlayıcıdan önce kurulur, sağlayıcı yayımlayana dek boştur |
| `KK.EVENT.CLIENT.<realm>.SUCCESS.*.UPDATE_CREDENTIAL` ve `….REMOVE_CREDENTIAL` → `core.keycloak` | bağ | Kişi parolasını, doğrulama uygulamasını ya da geçiş anahtarını değiştirdi. Gövdede ek olarak yalnız türü taşıyan `credentialType` var; amaç kişiye haber vermek, eşitleme değil ([giriş bilgisi olayları eki](../adr/0071-cross-service-events-go-through-rabbitmq-and-core-orchestrates.md)). Bağlar sağlayıcının 3.7.0 sürümünden önce kurulur, yoksa olaylar `unrouted`'a düşer |
| `KK.EVENT.CLIENT.<realm>.SUCCESS.*.FEDERATED_IDENTITY_LINK` ve `….REMOVE_FEDERATED_IDENTITY` → `core.keycloak` | bağ | Var olan hesaba bir giriş hesabı (YTÜ Microsoft) bağlandı ya da kişi bağı kaldırdı. Gövde yalnız kimlikler; amaç kişiye haber vermek ([giriş hesabı olayları eki](../adr/0071-cross-service-events-go-through-rabbitmq-and-core-orchestrates.md)). Bağlar sağlayıcının 3.8.0 sürümünden önce kurulur, yoksa olaylar `unrouted`'a düşer |
| `core.events` → `skymail.core` (+ DLQ, `skymail.retry` ve bekleme kuyrukları) | bağ, quorum kuyruk | core'un yayımladığı üyelik olayları (`core.member.*`, `core.yk.*`, `core.account.*`), SkyMail'in kuyruğu (aynı ek) |
| `core.events` → `skynotify.core` (+ DLQ, `skynotify.retry` ve bekleme kuyrukları) | bağ, quorum kuyruk | SkyNotify yalnız `core.account.*` olaylarını alır. |
| `skymail.commands` → `skymail.exchange` (+ DLQ; `skymail-exchange.retry` ve bekleme kuyrukları) | direct exchange (alternate exchange yok: yönlendirilemeyen komut geri döner, giden kutusunda kalır), quorum kuyruk | SkyMail'in takma ad komutları (`skymail.alias.add`, `skymail.alias.remove`), Exchange işçisinin kuyruğu ([ADR-0104](../adr/0104-skymail-alias-commands-go-to-an-exchange-worker-over-rabbitmq-as-claim-checks-with-least-privilege.md)). Komutta adres yok: işçi kaydı `GET /v1/exchange-commands/{id}`'den okur |
| `skymail.events` → `skymail.alias` (+ DLQ, `skymail.retry` ve bekleme kuyrukları) | topic exchange (policy `events`), quorum kuyruk | İşçinin sonuçları (`skymail.alias.added`, `.removed`, `.failed`), SkyMail'in kuyruğu ([ADR-0104](../adr/0104-skymail-alias-commands-go-to-an-exchange-worker-over-rabbitmq-as-claim-checks-with-least-privilege.md)) |

### Hesap silme için hazırlanan kuyruklar

SkyNotify ve SkyMail bugün `core.account.erasure_started` olayını alınca
hesaba erişimi engeller. [Silme işlemini başlatacak](../adr/0106-account-erasure-reaches-services-over-rabbitmq-as-an-event-with-a-claim-check-and-core-tracks-their-replies.md)
`core.account.erasure_requested` olayını da mevcut `core.account.*`
bağlarından alacaklar.

| Exchange | Yönlendirme anahtarı | Kuyruk | Bağ |
| --- | --- | --- | --- |
| `skynotify.events` | `skynotify.account.erasure_completed` | `core.erasure` | Kurulu |
| `skymail.events` | `skymail.account.erasure_completed` | `core.erasure` | Kurulu |
| `forms.events` | `forms.account.erasure_completed` | `core.erasure` | Kurulu |
| `core.events` | `core.account.erasure_requested` | `forms.core` | Forms tüketicisi yayımlandığında kurulacak |

`core.erasure` kuyruğuna giden bağlar kuruldu. Servisler henüz silme
yanıtı yayımlamıyor. `forms.core` kuyruğu da kuruldu. Tüketici hazır
olana kadar silme istekleri birikmesin diye `core.events` bağı bekletiliyor.

`core.account.erasure_requested` olayının `data` alanında yalnız `request_id`
ve `sub` taşınacak. Gerekli e-posta adreslerini yalnız `account-erasures:read`
yetkisine sahip `skynotify-backend` ve `forms` servis hesapları
`GET /v1/account-erasures/{request_id}` ile core'dan okuyabilecek. Core,
olayı yayımladıktan sonra yalnızca istek açıkken ve çağıran servisin
`event` ya da `both` yolundaki adımı henüz onaylanmamışken adresleri
döndürecek. SkyMail silme işlemi için adres istemeyecek.

Servis, silme tamamlandığında yanıt olayının `data` alanında yalnız
`request_id`, `completed_at` ve `counts` gönderecek. Yanıtın `id` değeri,
servise özgü sabit ad alanında `request_id`, `/` ve tetikleyen olayın
`id` değeri birleştirilerek UUIDv5 ile üretilecek. Aynı olay tekrar
teslim edilirse yanıtın kimliği değişmeyecek. Core aynı silme isteğini
yeni bir olay olarak yayımlarsa `request_id` korunacak, hem olay hem
yanıt yeni birer kimlik alacak.

## Zarf kuralı (CloudEvents 1.0)

[ADR-0071](../adr/0071-cross-service-events-go-through-rabbitmq-and-core-orchestrates.md) eki 2026-12-04'ün kısa hâli; CI her belgenin her örneğini buna karşı
denetler.

| Öznitelik | Kural | Örnek |
| --- | --- | --- |
| `specversion` | `1.0` | |
| `id` | Yayıncı kapsamında tekildir. Aynı giden kutusu satırı tekrar gönderildiğinde değişmez. | UUID |
| `source` | Yayıncının sabit, mutlak URI'si; ortama göre değişmez | `https://forms.yildizskylab.com`, `https://api.yildizskylab.com` (core), `https://e.yildizskylab.com/realms/e-skylab` (Keycloak realm issuer) |
| `type` | Ters DNS, `com.yildizskylab.<servis>.<kayıt>.<olay>`, küçük harf | `com.yildizskylab.forms.response.created` |
| `time` | RFC 3339, UTC | `2026-12-04T12:00:00Z` |
| `datacontenttype` | `application/json` | |
| `dataschema` | `tag:yildizskylab.com,2026:schema:<tür öneksiz>:<sürüm>`; belgedeki JSON Schema'nın `$id`'si | `tag:yildizskylab.com,2026:schema:forms.response.created:1` |
| `subject` | İsteğe bağlı; konulursa `<kayıt>/<id>`, iç içe `<kayıt>/<id>/<alt kayıt>/<id>` | `users/<id>`, `users/<id>/groups/<id>` |
| `traceparent` | İsteğe bağlı (Distributed Tracing uzantısı) | |

Kip, AMQP bağlamasının iki kipinden biridir: **yapılı** (content-type
`application/cloudevents+json`, öznitelikler ve `data` gövdede; Forms, core)
ya da **ikili** (öznitelikler `cloudEvents_<ad>` başlıkları, gövde veri,
content-type `datacontenttype`; Keycloak). Tüketici ikisini de okur. Ayraç
`_`'dir (bağlamanın ana metni; yayımlanmış v1.0.2 yalnız `cloudEvents:`'u yazar,
tüketici ikisini de okur). `content-encoding` yalnız gzip gibi bir içerik
kodlaması uygulanınca yazılır, karakter kümesi değildir.

Broker bağlantısı `RABBITMQ_TLS=true` (Keycloak'ta `KK_TO_RMQ_USE_TLS=true`) ile
TLS kurulur; varsayılan kapalıdır. CloudEvents'in gizlilik ve güvenlik
bölümündeki alan verisinin şifrelenmesi SHOULD'u açıktır ([ADR-0071](../adr/0071-cross-service-events-go-through-rabbitmq-and-core-orchestrates.md) eki
2026-12-04).

## Doğrulama

- Bu depo: `.github/workflows/events.yml`, `docs/events/*.asyncapi.json`.
- Her ürün deposu kendi belgesini aynı denetleyiciyle doğrular
  ([`tools/asyncapi/check.cjs`](../../tools/asyncapi/check.cjs); kopyası
  Keycloak'ta `tests/asyncapi`, core'da `scripts/asyncapi`):
  1. belge resmi AsyncAPI ayrıştırıcısıyla (`@asyncapi/parser`; hata = kırmızı),
  2. her mesajın örneği var ve örnek başlık ve gövde şemasına uyar (ajv),
  3. her örnek yukarıdaki zarf kuralına uyar.
  4. gönderilen olayın `dataschema`'sı verinin JSON Schema'sının `$id`'sidir;
     tüketicinin şeması `$id` taşımaz,
  5. ikili kipte her öznitelik başlığı 256 baytın altındadır (RabbitMQ daha
     uzun 0-9-1 dizesini AMQP 1.0'a `binary` olarak verir).
- Denetleyici burada kanoniktir; Dependabot yalnız bunu izler, ürün kopyaları
  onunla birlikte bayt bayt güncellenir (gece işi denetler). [ADR-0064](../adr/0064-public-sites-take-only-tokens-and-interactive-components-from-skylcn-ui.md)'ün
  Dependabot kuralı skylcn-ui bağımlılıkları içindir, CI araçları dışındadır.
- Üretici testi örnekleri kendi koduyla birebir üretir (Keycloak
  `AsyncApiContractTest`). Belge, kod ve test aynı PR'da değişir.

## Tüketici sözleşmeleri (consumer-driven)

- Tüketicinin `receive` şeması onun sözleşmesidir. [`contracts.json`](contracts.json)
  hangi yayıncı belgesinin hangi tüketici belgesine gittiğini depo + yol +
  SHA-256 ile yazar; [`tools/asyncapi/contracts.cjs`](../../tools/asyncapi/contracts.cjs)
  iki yönü denetler: yayıncı örneği türü aynı olan tüketici mesajının başlık ve
  gövde şemasına, tüketici örneği yayıncının send şemasına (enum daraltma
  yakalanır). Yayıncının örneklerinden yalnız kendi türleri
  (`com.yildizskylab.<yayıncı>.`) denetlenir: core'un gecikmeli yeniden deneme
  kopyası gibi yeniden gönderilen başka bir yayıncının olayı onun değildir. Bir
  ürünün iki süreci tek ad alanını paylaşır (`namespace`: SkyMail'in arka ucu ve
  Exchange işçisi, `com.yildizskylab.skymail.`). Tüketici yalnız aldığı türlerle
  sözleşir: yayıncının, tüketicinin hiçbir mesajının almadığı türü o tüketici
  için denetlenmez; hiçbir tüketicinin almadığı tür uyarıdır, hata değil
  (AsyncAPI'de alıcısız `send` meşrudur; ters yön yine her tüketici örneğini
  yayıncıya karşı denetler). Belgeler deposunun main'inden okunur; özet farklıysa kırmızı,
  dosya henüz yoksa uyarı. Her e-skylab PR'ında, her gece ve elle koşar
  (`.github/workflows/events.yml`); gece koşusu ayrıca tüketicinin yayıncı
  kopyalarının özetini yayıncının main'iyle ve ürünlerdeki denetleyici
  kopyalarını bu depoyla karşılaştırır.
- **Yayıncının PR'ı** (can-i-deploy): yayıncının CI'ında bir adım,
  `uses: skylab-kulubu/e-skylab/.github/actions/event-contract@<commit SHA>`
  (`producer`, `document`); aday belge tüketicilerin main'deki şemalarına
  karşı iki yönde. Eylem e-skylab main'indeki bir commit'in tam SHA'sına
  sabitlenir (dal ya da `@main` değil). Keycloak'ın `static` işi bunu yapar.
- **Yeni tüketici ya da tüketici değişikliği** `contracts.json`'a girince
  yayıncıların eylem sabiti o commit'e güncellenir: eylem manifesti çağrıldığı
  commit'ten okur, eski sabit yeni tüketiciyi görmez.
- Tüketicinin çözücü testi yayıncı belgelerinin kopyasıyla koşar (core:
  `contracts/`, `TestProducerExamplesAreReadByCore`); core'un CI'ı kopyanın
  özetini manifestteki SHA-256 ile çevrimdışı karşılaştırır.
- Neden Pact değil: Pact'ın mesaj sözleşmesi bir broker hizmeti ve her dile
  (Java, Go, .NET) kütüphane ister. Şema ve örnek zaten AsyncAPI belgesinde;
  aynı "tüketicinin beklediğini yayıncı karşılıyor mu" sorusu ek hizmetsiz
  yanıtlanır.

Yerelde: `npm ci --prefix tools/asyncapi --ignore-scripts && node tools/asyncapi/check.cjs docs/events/*.asyncapi.json`.

## Yeni olay ya da tür

1. [ADR-0071](../adr/0071-cross-service-events-go-through-rabbitmq-and-core-orchestrates.md)'e ek (yeni tür ya da anlam değişikliği; alan eklemek şema sürümünü
   değiştirmez, alan çıkarmak ya da anlamını değiştirmek artırır).
2. Yayıncının `asyncapi.json`'una mesaj, şema ve örnek; üretici testi.
3. Tüketicinin belgesine `receive`, tüketici testi.
4. Yayın başlamadan her tüketicinin bağını ops topolojisinde doğrulayın.
   `*.events` üzerinden yayımlanan olay yalnızca hiçbir bağ eşleşmezse
   `unrouted`'a düşer. Başka bir bağ eşleşirse eksik bağın olduğu tüketici
   olayı alamaz ve `unrouted` bunu göstermez. `skymail.commands` için
   yönlendirilemeyen komut yayıncıya döner ve giden kutusunda kalır.
5. Bu sayfadaki tablo.
