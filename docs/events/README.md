# Olay kataloğu (RabbitMQ)

Servisler arası olayların dizini ([ADR-0071](../adr/0071-cross-service-events-go-through-rabbitmq-and-core-orchestrates.md); katalog ve zarf kuralı: [ADR-0071](../adr/0071-cross-service-events-go-through-rabbitmq-and-core-orchestrates.md)
eki 2026-12-04). Sözleşmenin kendisi makinece okunur AsyncAPI 3.0 belgeleridir
ve **olayı yayımlayanın deposunda** durur; bu sayfa onları ve broker
topolojisini bir arada gösterir.

## Nerede ne var

| Exchange | Yayıncı (sahip) | Üretici sözleşmesi | Tüketici kuyrukları |
| --- | --- | --- | --- |
| `keycloak.events` | Keycloak, `keycloak-to-rabbitmq` sağlayıcısı | [`e-skylab-keycloak/rabbitmq-provider/asyncapi.json`](https://github.com/skylab-kulubu/e-skylab-keycloak/blob/main/rabbitmq-provider/asyncapi.json) | `core.keycloak` |
| `forms.events` | Forms (Fatih) | [`forms.asyncapi.json`](forms.asyncapi.json) — Forms'un deposuna taşınana kadar burada | `core.forms` |
| `core.events` | core | [`core-backend/asyncapi.json`](https://github.com/skylab-kulubu/core-backend/blob/main/asyncapi.json) (`send`) | `skymail.core` |
| `skymail.commands` (direct) | SkyMail | [`skymail-backend/asyncapi.json`](https://github.com/skylab-kulubu/skymail-backend/blob/main/asyncapi.json) (`sendAliasCommands`) | `skymail.exchange` (Exchange işçisi; [ADR-0104](../adr/0104-skymail-alias-commands-go-to-an-exchange-worker-over-rabbitmq-as-claim-checks-with-least-privilege.md): komut adres taşımaz) |
| `skymail.events` | SkyMail'in Exchange işçisi | [`skymail-backend/exchange-worker/asyncapi.json`](https://github.com/skylab-kulubu/skymail-backend/blob/main/exchange-worker/asyncapi.json) (`sendAliasResults`) | `skymail.alias` |

Tüketici de okuduğunu kendi belgesinde `receive` olarak yazar:
[`core-backend/asyncapi.json`](https://github.com/skylab-kulubu/core-backend/blob/main/asyncapi.json)
(`core.keycloak`, `core.forms` ve DLQ'ları),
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
| `keycloak.events`, `forms.events`, `core.events` | topic exchange, durable | Yayıncının exchange'i; routing key olay türünün `com.yildizskylab.` öneksiz hâli (Keycloak: kendi `KK.EVENT.…` biçimi) |
| `unrouted` | fanout exchange + quorum kuyruk (1 gün, en çok 10000) | `*.events` exchange'lerinin alternate exchange'i (policy `events`): hiçbir bağa uymayan mesaj buraya düşer, izleme uyarır |
| `core.keycloak`, `core.forms` | quorum kuyruk | Teslim sınırı 5, at-least-once dead-letter, `reject-publish`, en çok 50000 (policy `consumers` ve kuyruk argümanları) |
| `dlx` | direct exchange | Ölü mektup exchange'i: her tüketici kuyruğu kendi adıyla `<kuyruk>.dlq`'ya bağlı |
| `core.keycloak.dlq`, `core.forms.dlq` | quorum kuyruk (14 gün, en çok 10000) | Geri alma ops'ta (shovel); tekrarı tüketici eler |
| `core.retry` | direct exchange | Gecikmeli yeniden deneme ([ADR-0071](../adr/0071-cross-service-events-go-through-rabbitmq-and-core-orchestrates.md) eki 2026-12-04): core'un tek `write`'ı. Kopya bekleme kuyruğuna adıyla gider; süresi dolunca `core.retry` üzerinden kuyruğun adıyla ana kuyruğa döner. Kopya olayın gövdesini, kimliğini ve `cloudEvents_*` başlıklarını korur, `skylab-retry-count` ve `skylab-retry-routing-key` ekler |
| `core.keycloak.retry.10s`, `.1m`, `.10m`, `.1h`; `core.forms.retry.…` aynı | quorum kuyruk, tüketicisiz | Bekleme: kuyruk geneli `x-message-ttl`, dead-letter `core.retry` → kuyruğun adı, at-least-once, `reject-publish`, en çok 50000 (policy `retries`). Dördüncü beklemeden sonraki hata DLQ'ya |
| `KK.EVENT.ADMIN.<realm>.SUCCESS.GROUP_MEMBERSHIP.*` → `core.keycloak` | bağ | Keycloak `GROUP_MEMBERSHIP` ([ADR-0071](../adr/0071-cross-service-events-go-through-rabbitmq-and-core-orchestrates.md)'in core.events eki): `resourcePath` ve `subject` `users/<id>/groups/<id>`; bağ ops topolojisiyle sağlayıcıdan önce kurulur, sağlayıcı yayımlayana dek boştur |
| `core.events` → `skymail.core` (+ DLQ, `skymail.retry` ve bekleme kuyrukları) | bağ, quorum kuyruk | core'un yayımladığı üyelik olayları (`core.member.*`, `core.yk.*`, `core.account.*`), SkyMail'in kuyruğu (aynı ek) |
| `skymail.commands` → `skymail.exchange` (+ DLQ; `skymail-exchange.retry` ve bekleme kuyrukları) | direct exchange (alternate exchange yok: yönlendirilemeyen komut geri döner, giden kutusunda kalır), quorum kuyruk | SkyMail'in takma ad komutları (`skymail.alias.add`, `skymail.alias.remove`), Exchange işçisinin kuyruğu ([ADR-0104](../adr/0104-skymail-alias-commands-go-to-an-exchange-worker-over-rabbitmq-as-claim-checks-with-least-privilege.md)). Komutta adres yok: işçi kaydı `GET /v1/exchange-commands/{id}`'den okur |
| `skymail.events` → `skymail.alias` (+ DLQ, `skymail.retry` ve bekleme kuyrukları) | topic exchange (policy `events`), quorum kuyruk | İşçinin sonuçları (`skymail.alias.added`, `.removed`, `.failed`), SkyMail'in kuyruğu ([ADR-0104](../adr/0104-skymail-alias-commands-go-to-an-exchange-worker-over-rabbitmq-as-claim-checks-with-least-privilege.md)) |

## Zarf kuralı (CloudEvents 1.0)

[ADR-0071](../adr/0071-cross-service-events-go-through-rabbitmq-and-core-orchestrates.md) eki 2026-12-04'ün kısa hâli; CI her belgenin her örneğini buna karşı
denetler.

| Öznitelik | Kural | Örnek |
| --- | --- | --- |
| `specversion` | `1.0` | |
| `id` | Yayıncı kapsamında tekil; yeniden yayımda değişmez (giden kutusu satırı) | UUID |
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

Açık, karar bekliyor: CloudEvents'in gizlilik ve güvenlik bölümündeki iki
SHOULD, broker bağlantısında TLS ve alan verisinin şifrelenmesi ([ADR-0071](../adr/0071-cross-service-events-go-through-rabbitmq-and-core-orchestrates.md) eki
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
4. ops topolojisine bağ (yayıncıdan önce kurulur; yoksa mesaj `unrouted`'a
   düşer).
5. Bu sayfadaki tablo.
