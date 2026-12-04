---
status: accepted
---

# Servisler arası olaylar RabbitMQ'dan geçer; core orkestratördür, alan servisleri core'u bilmez

_Güncelleme (2026-11-24): Karar 3'te SkyMail alan servisi değil, ortak teslim hizmetidir; ilke aşağıdaki ekte. Karar 6'daki saklama satırları ADR-0062'ye eklendi._

_Güncelleme (2026-12-04): core üyelik değişikliklerini `core.events`'te yayımlar; Keycloak'ın `GROUP_MEMBERSHIP` olayı seçilen türlere girer. Ayrıntı en alttaki ekte._

Bugün servisler arasında tek kalıp, OAuth client credentials'lı HTTP. Forms her cevabı kendi giden kutusundan core'a `POST /v1/forms/{formId}/responses` ile bildiriyor ve core'un yanıt koduna göre yeniden deniyor. Yani Forms core'un bilet alanını biliyor. Fatih'in ilkesi bunun tersi: core orkestratör ve ana mikroservis; Forms ve öteki servisler core'u bilmez, core onları bilir. Yakın istekler de aynı yöne itiyor:
- geri bildirim formu, form kapanınca core'un haberdar olmasını istiyor (ADR-0069);
- e-postayla kayıt core'a haber vermiyor, core 5 dakikalık eşitlemeyle yakalıyor (core-backend #270);
- Forms'a "form kapandı" için core'a özel bir uç yazdırmak ilkeye aykırı.

RabbitMQ Java döneminde vardı (`super-skylab-rabbitmq`). Tek tüketicisi Java'nın kullanıcı eşitlemesiydi. Go core'a geçişte eşitleme JIT'e döndü (ADR-0008), broker cutover'da durduruldu. Keycloak imajında `keycloak-to-rabbitmq` sağlayıcısı (exchange `keycloak.events`) kaldı. ADR-0045 ve ADR-0051 broker'ı "production'da yok, tüketicisi yok" gerekçesiyle reddetti. Eski kurulumun sorunları: elle compose, yönetim arayüzü herkese açık bir alan adında, varsayılan parola git'te, olaylarda IP ve e-posta.

Karar (Yusuf, 2026-10-20: RabbitMQ kurulur; Fatih'in ilkesiyle core orkestratördür. Karar 9 orkestratörün, 2026-10-20. Karar 10–16 Yusuf'un, 2026-10-21: ilk sürümdeki açık sorular kapandı, her biri önerilen seçenekle):

1. **Servisler arası olaylar RabbitMQ'dan geçer.** Olay "şu oldu" der ve cevap beklemez. Yayıncı tüketiciyi bilmez. Her yayıncının kendi topic exchange'i var (`forms.events`, `keycloak.events`; sonra `core.events`, `skymail.events`). Routing key olay türüdür (`forms.response.created`).
2. **Komutlar HTTP kalır.** Sonucunu bekleyen istekler olay değildir: Erasure command (ADR-0051), posta ve bildirim gönderimi (ADR-0045, ADR-0070), Forms'ta Okuyucu kaldırma. core bunları çağırmaya devam eder.
3. **core orkestratördür; alan servisleri core'u bilmez.**
   - Kural alan servisleri içindir: Forms, SkyMail, inscribed. Bunlar core'un alan uçlarını, rollerini ve yanıt kodlarını bilmez.
   - core'un istemcileri kuralın dışındadır: ön yüzler ve BFF'ler (Account center, admin paneli, sky-app, siteler) ile etkinlik uygulamaları (Place, Guessr).
   - Ortak platform hizmetleri istisnadır: kullanıcı okuma, media, kısa link, hesap erişim kapısı.
   - core'un sahip olduğu iki ortak kayıt istisnadır (karar 13 ve 14): Davet onayı yazımı (ADR-0062) ve kitle okuma (ADR-0067, ADR-0070).
4. **Kurulum.**
   - Her ortamda (production, sandbox) ayrı, tek düğüm RabbitMQ 4.x (karar 10).
   - Dokploy uygulaması, digest'li imaj, kalıcı volume, bellek sınırı.
   - Ağ: ortama ait `sky-lab-<ortam>-events` (`internal`; rotator, topoloji ve izleme yan konteyneri için `attachable`), ADR-0061'in ağ tablosuna bir satır. Dışarı port ve Traefik rotası yok. Yönetim arayüzü yalnız SSH tüneliyle.
   - Kuyruklar tek düğümde de quorum: teslim sınırı ve at-least-once dead-letter için.
   - Exchange, kuyruk ve policy'leri ops bir dosyadan kurar, servisler kurmaz.
   - Yedek alınmaz: kaynak, yayıncıların giden kutusu ve veritabanlarıdır.
5. **Zarf ve kişisel veri.**
   - Zarf CloudEvents 1.0, JSON yapılı mod (`application/cloudevents+json`): `specversion` (`1.0`), `id`, `source`, `type`, `time`, `datacontenttype`, `dataschema` (şema sürümü) ve `data`. Mesaj kalıcıdır (`delivery-mode 2`).
   - `id`, yayıncının giden kutusu satırının kimliğidir ve yeniden yayımda değişmez. Tüketicinin tekrar elemesi buna dayanır.
   - Mesajda yalnız kimlikler (ör. Keycloak `sub`; takma adlı kişisel veridir) ve tüketicinin karar vermesi için gereken alanlar var. E-posta, ad, telefon, IP ve serbest metin yoktur. Gereken tüketici yayıncının API'sinden okur (misafirin iletişim bilgisi için karar 11). Kuyruk ve DLQ kopyalarına silme isteği ulaşamaz.
   - **Gizli alan değerleri kısa koddur:** olaya yalnız `[A-Za-z0-9_-]{1,100}` biçimine uyan değer girer. Uymayan değer (e-posta, ad, boşluklu metin) olaya konmaz, cevapta kalır. Forms bunu biçim süzgeciyle ya da formda alan başına "olayda gider" işaretiyle uygular; hangisi olduğu Fatih'in seçimi, biçim kuralı ikisinde de geçerli.
   - Olay o anki durumu ve bir `version` taşır. Sıra garanti değildir.
6. **Güvenilirlik.**
   - Yayıncı olayı iş kaydıyla aynı işlemde giden kutusuna (transactional outbox) yazar, publisher confirms ile yayımlar, onay gelince siler.
   - Tüketici elle ack verir ve olay kimliğini yan etkiyle aynı işlemde kaydedip tekrarları eler. Birkaç denemeden sonra mesaj DLQ'ya gider.
   - Kaçan olaylar için core günde bir yayıncıdan çeker. Keycloak için core-backend #270'in eşitlemesi kalır, olay onu yalnız uyandırır.
   - **Saklama:**
     - Ana kuyrukta TTL yok. Uzunluk sınırı dolunca yayın reddedilir, olay giden kutusunda bekler.
     - DLQ 14 gün, `unrouted` 1 gün.
     - Tüketicinin olay kimliği kaydı 30 gün.
     - Giden kutusu satırı onayda silinir, onaysız kalırsa 7 gün sonra bırakılır.
     - DLQ'daki kimlikler hesap silme için tanınan 30 gün içinde düşer. Bu satırlar ADR-0062'nin saklama tablosuna eklenecek (ADR-0062 bu ADR'la değişmez).
7. **Güvenlik.**
   - Her servisin kendi RabbitMQ kullanıcısı var: yalnız kendi exchange'ine kendi önekiyle yazar ya da yalnız kendi kuyruğunu okur, hiçbir şey kuramaz.
   - Parolalar OpenBao'da (ADR-0049) ve gece döner. Bu ADR, ADR-0050'yi yeni bir `rabbitmq` sınıfıyla genişletir: veritabanı gibi iki kullanıcı dönüşümlü, Keycloak'unki pazar gecesi.
   - İkinci sunucu gelirse iç ağda TLS açılır.
8. **Keycloak.**
   - Mevcut sağlayıcı kullanılır, biçimi korunur.
   - Fork, IP'yi, `sessionId`'yi, `details`'i ve admin temsilini yayımlamayacak ve yalnız seçilen olay türlerini gönderecek şekilde değişir.
   - Realm dinleyicisini reconciler yönetir.
9. **Servis içi iş kuyrukları Postgres'te kalır** (orkestratör, 2026-10-20). SkyMail'in `mail_queue`'su ve core'un işçileri RabbitMQ'ya taşınmaz. RabbitMQ yalnız servisler arası olay dağıtımı içindir.
10. **Ortam başına ayrı örnek** (Yusuf, 2026-10-21). Production ve sandbox'ın kendi RabbitMQ'su var, tek örnekte iki vhost yok. ADR-0061'in ortam ayrımına uyar. RabbitMQ'nun bellek ve disk alarmı düğümün bütün yayıncılarını durdurduğu için bir ortam ötekini durdurmaz.
11. **Misafirin adı ve e-postası olayda yok** (Yusuf, 2026-10-21). core misafir biletini yazarken bunları Forms'un tek cevap iç ucundan okur: ince olay, "claim check" kalıbı. Kişisel veri olay akışına, kuyruk ve DLQ kopyalarına girmez.
12. **Eski `super-skylab-rabbitmq` hemen silinir** (Yusuf, 2026-10-21). Yeni sandbox beklenmez, kurulum temiz yapılır. Silme salt okur envanterden (kimlik ve volume adı) sonra, konteyner ve volume adıyla yapılır. Genel `prune` yok.
13. **Davet onayı yazımı istisna kalır** (Yusuf, 2026-10-21). Forms, Place ve Guessr rızayı core'un kaydına `POST /v1/consents` ile eşzamanlı yazar (ADR-0062). core rıza merkezidir. Rıza kaydının tek kaynağı merkez olduğu için yazım eşzamanlıdır. Rızadan doğan olayları gerekirse merkez yayımlar.
14. **Kitle okuma istisna kalır** (Yusuf, 2026-10-21). SkyMail kitleyi ve kişi başına izinli kanalları gönderim anında core'dan okur (ADR-0067, ADR-0070). Kopya tutulmaz, liste her zaman günceldir.
15. **ADR-0066 eki karar 10'daki 409 `registration_closed` adımı düşer** (Yusuf, 2026-10-21). Forms core'a sormaz ve core'un yanıt kodunu tanımaz. Cevap olayını yayımlar, karar core'undur.
16. **Kapalı başvuruya gelen Forms cevabı `submittedAt`'e göre ayrılır** (Yusuf, 2026-10-21).
    - Cevap kapanıştan **önce** gönderilmişse bilet yazılır, onayı kapanıştan sonra gelse bile.
    - Kapanıştan **sonra** gönderilmişse bilet yazılmaz. Cevap Forms'ta kalır, düzenleyen kişiyi panelden elle ekleyebilir.
    - `submittedAt` yoksa ya da ayrıştırılamıyorsa bilet yazılır. Bu durum geçiş dönemindeki HTTP raporu için; Fatih'e forms-backend#37'de böyle söylendi.
    - Ayrıntı ADR-0066'nın 2026-10-21 ekinde.

## Consequences

- **ADR-0051'in "message broker" reddinin dayanağı**, ADR-0071'in broker'ı production'da çalışmaya başlayınca geçerliliğini yitirir. Kararın kendisi değişmez: silme bir komuttur, her servisin onayını bekler, adresleri yalnız çağrı süresince taşır. Bu yüzden HTTP kalır. Aynısı ADR-0045'in RabbitMQ'lu posta reddi için geçerli: posta gönderimi bir komut olarak SkyMail'e HTTP ile gider.
- **ADR-0008:** Keycloak olayı kimlik verisi taşımaz. Yalnız core-backend #270'in periyodik turunu uyandırır, veri yine Keycloak'tan okunur. Kimlik eşitlemesi RabbitMQ'ya dayanmaz.
- **ADR-0069:** Forms'un cevap bildirimi (davet kodu dahil) ve "form kapandı" haberi olayla gelir: `forms.response.created` (gizli alanlar) ve `forms.form.updated`.
- **ADR-0066 eki karar 10** karar 15 ve 16 ile değişir: 409 adımı düşer, kapalı başvuruya gelen cevap `submittedAt`'e göre ayrılır. ADR-0066'ya 2026-10-21 eki yazıldı, CONTEXT Registration closure buna göre düzeltildi.
- **ADR-0070:** bildirim isteği bir komuttur, `Idempotency-Key`'li HTTP ile gider; broker yalnız olaylar içindir. ADR-0070'teki eski "Broker yoktur" cümlesi buna göre düzeltildi.
- **Forms:**
  - Cevap bildirimi giden kutusu genelleşir ve RabbitMQ'ya yayımlar: `forms.response.created`, `forms.response.status_changed`, `forms.form.updated`.
  - Genel "gizli alan" gelir (davet kodu bunlardan biri), karar 5'teki biçim kuralıyla.
  - Dar bir okuma rolüyle iç okuma uçları gelir: form durumu, sayfalı cevaplar, tek cevap.
  - Olay ve alan adlarını Fatih kesinleştirir. Kütüphane (RabbitMQ.Client ya da MassTransit) onun seçimi.
- **core:**
  - Yeni tüketici paketi (amqp091-go), olay kimliği tablosu, metrikler.
  - Keycloak olaylarıyla eşitlemeyi uyandırır. Forms olaylarıyla bilet ve geri bildirim kurallarını işletir. Günlük çekme işçisi.
  - İkili dönemden sonra `POST /v1/forms/{formId}/responses` ve `ticket:forms` kalkar.
- **ops:**
  - Ortam başına kurulum wizard'ı ve topoloji dosyası.
  - Rotatorda `rabbitmq` sınıfı.
  - İzleme zamanlayıcısı: DLQ ve `unrouted` > 0, kuyruk derinliği ya da yaşı, tüketicisiz kuyruk, kaynak alarmı. Uyarılar rotatorun uyarı yolundan gider.
  - Eski `super-skylab-rabbitmq` yeniden kullanılmaz, salt okur envanterden sonra adıyla silinir (karar 12).
- **Keycloak:** sağlayıcı süzgeci. `KK_TO_RMQ_*` ortam referansları. `eventsListeners` reconciler'a girer, bugünkü "dinleyiciler elle kalır" testi değişir.
- **Forms issue'ları:**
  - #38'in "form kapanınca haber" maddesi `forms.form.updated`'e, davet kodu gizli alana döner.
  - #36 HTTP komutu olarak kalır ama YK'yı bilmeyen bir adla.
  - forms-frontend#34, `purpose=feedback` yerine panelden Skyforms'a form açılışındaki Forms'un kendi seçeneklerini kullanır.
  - #37 kapanır: Forms core'un yanıt kodlarına bakmaz, 409 önerisi geri çekilir, Forms'ta değişiklik gerekmez (karar 15).
- **Yeni durumlu servis.** Volume kaybında topoloji dosyadan, kullanıcılar OpenBao'dan yeniden kurulur. Aradaki olayları giden kutuları ve günlük çekme kapatır.

## Endüstri uygulamasıyla karşılaştırma

**Uyanlar:**
- RabbitMQ belgesinin veri güvenliği tarifi: kalıcı mesaj, durable kuyruk, publisher confirms, elle ack ve idempotent tüketici, sınırlı prefetch.
- Quorum kuyruğun teslim sınırı ve at-least-once dead-lettering (`overflow: reject-publish`).
- Erişim kontrolü: vhost başına configure, write ve read; topic exchange'de routing key izni; `guest` yok.
- CloudEvents 1.0 zorunlu öznitelikleri (`id`, `source`, `specversion`, `type`) ve `source`+`id` tekilliği.
- Transactional outbox ve idempotent consumer kalıpları (microservices.io).
- Microsoft'un .NET mikroservis rehberindeki ayrım: integration event yayımlanır ve cevap beklemez, sonucu beklenen istek ayrı tutulur.
- Entra'nın kullanıcı eşitlemesi periyodiktir, olay onu hızlandırır (core-backend #270 aynı modeli izler).
- İnce olay ve "claim check": kişisel veri olayda değil, tüketici kaynaktan okur (karar 11).
- Rıza merkezi: rıza merkeze eşzamanlı yazılır, çünkü rıza kaydının tek kaynağı merkezdir; olayları merkez yayımlar (karar 13).
- Microsoft Customer Insights Journeys: kitle gönderim anında okunur, kopya tutulmaz (karar 14).
- Azure Service Bus topic ve subscription, `MaxDeliveryCount` ve dead-letter alt kuyruğu bizim exchange, kuyruk, `delivery-limit` ve DLQ'muzla aynı kalıp. Event Grid CloudEvents 1.0'ı doğrudan kullanır.

**Sapmalar (hepsi):**
1. **Tek düğümde quorum kuyruk.** Belge üçten az düğümün tam güvence vermediğini söyler. Çoğaltma için değil, teslim sınırı ve at-least-once DLQ için seçildi.
2. **CloudEvents'in AMQP bağlaması AMQP 1.0 içindir.** İstemcilerimiz AMQP 0-9-1, yalnız yapılı mod kullanılır.
3. **Tür adlarında ters DNS öneki yok.** Platform içi.
4. **Keycloak olayları CloudEvents değil, giden kutusuz ve confirms'süz.** Kayıp periyodik eşitlemeyle kapanır.
5. **Gecikmeli yeniden deneme kuyruğu yok.** Süreç içinde birkaç deneme, sonra DLQ ve elle geri alma.
6. **Broker tarafında tekrar eleme yok** (Service Bus'ta var). Tekrar eleme tüketicide.
7. **Topolojiyi ops kurar, kütüphaneler kurmaz.** Servis kullanıcılarına configure izni verilmez.
8. **Giden kutusu 7 gün sonra vazgeçer** (Forms'un bugünkü davranışı). Kalıpta aktarıcı başarıya kadar dener. Arayı günlük çekme kapatır.
9. **Komutlar broker'dan geçmez.** Microsoft rehberi zamansal bağımlılığı azaltmak için asenkron komut mesajlarını da önerir. Bizde komutun sonucu bekleniyor, silme komutundaki adres kalıcı bir kopyaya (kuyruk, DLQ) yazılmamalı (ADR-0051).
10. **Şema kaydı ve AsyncAPI kataloğu yok.** Sözleşme bu ADR'da, SPEC'te ve kodda. Makinece okunur katalog sonraki adım.
11. **Tek broker örneği tek arıza noktası.** Kesintide yayın giden kutusunda bekler, tüketiciler yeniden bağlanır, Keycloak olayları kaybolur ve eşitleme turu yakalar.
12. **İki alan servisi çağrısı core'a gider** (karar 13 ve 14): Forms'un rıza yazımı ve SkyMail'in kitle okuması. Saf olay mimarisinde ikisi de olayla yapılırdı (rıza olayı, kitlenin olayla beslenen kopyası). Rızada kaydın tek kaynakta hemen yazılması, kitlede güncellik için eşzamanlı çağrı seçildi.

## Considered Options

- **Forms'tan genel, imzalı webhook** (Standard Webhooks, HMAC-SHA256; Typeform, Tally ve Jotform'un kalıbı): yeni servis gerektirmez, giden kutusu iskeleti hazır. Ama her yeni tüketici için yayıncıda abonelik yönetimi gerekir, Keycloak olaylarını kapsamaz, teslim kuralı ve yeniden deneme her yayıncıda yeniden yazılır. Yusuf olayların tek yerden geçmesini seçti.
- **Bugünkü durum (Forms core'a özel çağrı yapar):** ilkeye aykırı. Forms core'un yanıt kodlarını yorumlar (#37).
- **Tek RabbitMQ örneği, iki vhost:** daha az bellek. Ama sandbox ve production uygulamaları aynı ağa girer (ADR-0061). RabbitMQ'nun bellek ve disk alarmı düğümün bütün yayıncılarını durdurur.
- **Eski `super-skylab-rabbitmq`'yu yeniden açmak:** 3.x, Dokploy dışı, eski ağ, git'te parola, içinde IP'li eski Keycloak olayları. Taşınacak veri yok.
- **Classic kuyruk:** daha hafif. Ama zehirli mesaj sınırı ve at-least-once dead-letter yok.
- **SkyMail'in iş kuyruğunu da RabbitMQ'ya taşımak:** kira, bütçe, alıcı durumu ve rapor SQL'de ve aynı işlemde. Servis içi iş kuyruğu için yerleşik kalıp Postgres kuyruklarıdır (River, Oban, GoodJob; `SKIP LOCKED`).
- **Kafka ya da NATS JetStream:** tek sunucuda daha ağır ya da ekipte deneyimi yok. Keycloak sağlayıcısı RabbitMQ için hazır.
- **MassTransit'i platform standardı yapmak:** v9 ticari lisanslı. Kütüphane seçimi servis sahibine bırakıldı.
- **Misafirin iletişim bilgisini olayda taşımak:** Fatih'e bir uç daha az. Ama adres 14 güne kadar DLQ kopyasında kalır ve silme isteği oraya ulaşamaz.
- **Eski konteyneri sandbox kurulana kadar tutmak:** geri dönülecek bir şey yok, içinde IP'li eski olaylar ve git'teki parolayla açılan bir yönetici var.
- **Rızayı ve kitleyi olaya çevirmek:** rıza olayının kaybı ya da gecikmesi rıza kaydını eksik bırakır. Kitlenin SkyMail'de kopyası tercihi ve ekip ağacını iki yerde tutar.
- **Kapalı başvuruda her Forms cevabını reddetmek (ADR-0066 eki karar 10'un ilk hâli):** kapanıştan önce gönderilip sonra onaylanan cevabın bileti sessizce kaybolurdu.
- **Kapalı başvuruda her Forms cevabına bilet yazmak:** kapanış Forms'tan gelenler için anlamını yitirirdi.

## Ek (2026-10-25): Forms'un postaları ve iki yeni olay (ADR-0075)

_Güncelleme (2026-11-24): ADR-0087 ile Forms postasına ilişkin kısımlar geri çekildi._

ADR-0075 karar 3'ü alan servislerinin birbirine de uygular: Forms SkyMail'i, SkyMail Forms'u bilmez. Forms'un postaları core'un bildirim kararına geçtiği için:

- **Olay listesi genişler.** `forms.response.status_changed` `nextFormId`, `returnedQuestionCount` ve `reviewedAt` alanlarını da taşır. İki yeni tür gelir: `forms.workflow_run.reopened` ve `forms.attempt.updated`. Karar 5 aynen geçerlidir: olaylarda yalnız kimlik ve karar alanları vardır.
- **İç okuma uçları genişler.** Aynı dar rolle uçlar şunları da verir: formun başlığı, yanıtın cevapları, `reviewNote`, `guestCopyEligible`, akış koşusunun yeniden açılma notu, gecikmiş değerlendirmeler ve gönderenin rolüyle yanıtlayanlar (karar 11'deki claim check).
- **Kitle okuma istisnası (karar 14)** form yanıtlayanlarını da kapsar. SkyMail kitleyi core'dan okur, core yanıtlayanları Forms'tan okur.

## Ek (2026-10-26): Keycloak grup silme olayı, zarfa `traceparent`; SkyMail bastırması olay olmaz

Kararlar (Yusuf, 2026-10-25 ve 2026-10-26). Karar 1–16 aynen geçerlidir. Bu ek yalnız Keycloak'ta seçilen türleri ve zarfı genişletir.

- **Keycloak'ta seçilen türlere grup silme girer (karar 8).**
  - Sağlayıcı admin olaylarını kaynak başına bir işlem kümesiyle seçer: `USER` için `CREATE`, `UPDATE`, `DELETE` (bugünkü); `GROUP` için yalnız `DELETE`. `GROUP` `CREATE`/`UPDATE` ve `GROUP_MEMBERSHIP` gönderilmez. Bağları olmadığı için `unrouted`'a düşer ve alarm çalardı.
  - Routing key `KK.EVENT.ADMIN.<realm>.SUCCESS.GROUP.DELETE`. `core.keycloak` kuyruğuna yalnız bu bağ eklenir.
  - Gövde öteki admin olaylarıyla aynıdır: `id`, `realmId`, `resourceType`, `operationType`, `resourcePath` (`groups/<id>`), `time`. Grup adı ve temsil yoktur.
  - core olayı yalnız uyandırıcı olarak kullanır (sapma 4). Silinen ekiplerin İletişim tercihi satırlarını temizleyen iş uyanır; veri yine Keycloak'tan okunur, günlük tur kalır.
  - Kişi silmede (`USER DELETE`; hesap konsolundan `DELETE_ACCOUNT` de) aynı yol izlenir: core kişiyi Keycloak'tan yeniden okur. Kişi Keycloak'ta yoksa ve core'da kişinin hesap silme isteği (ADR-0051) yoksa tercih satırlarını siler.
- **Zarfa isteğe bağlı `traceparent` (karar 5).**
  - CloudEvents Distributed Tracing uzantısıdır, W3C Trace Context biçiminde: `00-<32 hex>-<16 hex>-<2 hex>`. `tracestate` yoktur.
  - Yayıncı, olayı doğuran HTTP isteğinin izi varsa doldurur; arka plan işinde boş bırakır.
  - Tüketici değer geçerliyse loglar. Geçersizse ya da yoksa yok sayar; olay bu yüzden reddedilmez.
  - Kişisel veri değildir. Alan eklemek olduğu için şema sürümü değişmez. Keycloak olayları CloudEvents olmadığı için taşımaz.
- **SkyMail bastırması olay olmaz.** `skymail.events` bu ekle açılmaz; karar 1'deki "sonra" hâli sürer.
  - Kişiye gösterim olay değil, SkyMail'in kişi ucudur (ADR-0075 karar 2, ADR-0073 eki 2026-10-26). core bastırma bilgisini hiçbir kararında kullanmaz.
  - Kişiye kendiliğinden bildirim (kutu, push) istenirse bu bir bildirim kararıdır ve ADR-0075 karar 1'e göre core'a girer (Forms postası için ADR-0087 ile geri çekildi). Olay yolu o gün yeniden değerlendirilir.
- **Saklama değişmez.** Karar 6'daki saklama listesine satır eklenmez: yeni giden kutusu ya da yeni tüketici tablosu yoktur.

**Endüstri uygulamasıyla karşılaştırma (bu ek).**
- **Uyan:** `traceparent` CloudEvents'in Distributed Tracing uzantısı ve W3C Trace Context'tir.
- **Sapma 13. `traceparent` var, toplayıcı yok.** OpenTelemetry'de iz bir toplayıcıya gider; bizde yalnız tüketici loguna yazılır. Yayıncı ve tüketici logları zaten olay `id`'siyle bağlanır. Toplayıcı ayrı bir iştir.
- **Sapma 4'ün devamı.** Keycloak grup silme olayı da giden kutusuz ve confirms'süzdür. Kaçan olayı core'un günlük temizlik turu kapatır.

## Ek (2026-11-24): SkyMail ortak teslim hizmetidir; her ürün kendi işlem postasını gönderir

Karar (Yusuf, 2026-11-24; sektör denetimi). ADR-0087, Forms'un postasını karar 3'e "iki yazılı istisna" diye yazmıştı. İstisna bugünü çözer ama bir sonraki ürün (Place, Guessr, SkyEvents, inscribed) kendi postasını göndermek istediğinde aynı tartışma yeniden açılırdı. Bu ek onu ilke yapar.

1. **SkyMail ortak teslim hizmetidir.** Kullanıcı okuma, media, kısa link ve hesap erişim kapısı gibi bir platform hizmetidir. Karar 3'teki alan servisleri listesinden çıkar: alan servisleri Forms ve inscribed'dır (sonraki ürünler de).
2. **Her ürün kendi işlem postasını doğrudan SkyMail'e gönderir.** Tetikleyiciye, alıcıya ve zamana ürün karar verir; SkyMail şablonu, gönderimi, yeniden denemeyi ve abonelik çıkışını yönetir. Gönderim bir komuttur (karar 2): `POST /v1/mail_tasks/single`, belirsiz yanıtta çift posta gitmesin diye `Idempotency-Key` ile.
3. **core yalnız kendi kaydına dayanan kararda girer:** İletişim tercihi, rıza (Davet onayı, tanıtım izni), kitle (üyeler) ve ekip. Bunları SkyMail gönderim anında core'un kontrol noktasına sorar (ADR-0072); ürün core'u araya koymaz.
4. **"Alan servisleri birbirini bilmez" alan servisleri arasında aynen kalır** (Forms, inscribed, etkinlik uygulamaları).

Sonuçlar:
- ADR-0087 karar 5'teki Forms → SkyMail `/single` çağrısı istisna olmaktan çıkar, bu ilkenin örneğidir. SkyMail'in Forms'a özel `form_mail_sources` ucu ADR-0075 karar 4'e ("iletişim servisi üreticiyi bilmez") istisna olarak kalır.
- ADR-0075 karar 3 ("Forms, SkyMail ve inscribed birbirini bilmez") SkyMail için geçmez.

**Endüstri uygulamasıyla karşılaştırma.** Uyan: bildirim platformu kalıbında olayı üreten ürün platformu doğrudan tetikler; platform kanalı, şablonu, yeniden denemeyi ve aboneliği yönetir (LinkedIn Air Traffic Controller, Knock, Microsoft Teams etkinlik akışı). Üretici ile teslim platformu arasına üçüncü bir iş servisi giren örnek yok. Sapma: tercih ve rıza kaydı platformda değil core'dadır; SkyMail onu gönderim anında sorar (karar 14).

Kaynaklar: LinkedIn https://engineering.linkedin.com/blog/2018/03/air-traffic-controller--member-first-notifications-at-linkedin · Knock https://knock.app/manuals/notification-infrastructure/how-to-choose-a-notification-infrastructure-platform · Microsoft Teams etkinlik akışı https://learn.microsoft.com/en-us/graph/teams-send-activityfeednotifications

## Ek (2026-12-04): core üyelik değişikliklerini `core.events`'te yayımlar

Karar (Yusuf, 2026-12-04; RabbitMQ uyum denetimi S3). RabbitMQ kullanımı sektörle tam uyumlu olur; zorunlu olmayan sapma kalmaz. SkyMail kulüpten ve YK'dan çıkışı bugün core'u yoklayarak öğreniyor (ADR-0100 ek k.8). Sektörde bu bir değişiklik bildirimidir, periyodik uzlaştırma yalnız güvenlik ağıdır. Üyeliği core yönetir (karar 3), bu yüzden değişikliği de core yayımlar. Karar 1–16 ve önceki ekler aynen geçerlidir; karar 1'deki `core.events` bu ekle açılır.

1. **Exchange.** `core.events`, topic ve durable; routing key olay türünün `com.yildizskylab.` öneksiz hâlidir (`core.member.joined`). Exchange'i ops kurar (karar 4 ve 7). core'un RabbitMQ kullanıcısı `core.events`'e yalnız `core.` önekli anahtarla yazar (yazma izni `^core\.(events|retry)$`); başka bir yayıncının exchange'ine yazamaz. Okuma izni yalnız tükettiği iki kuyruktur (`^core\.(forms|keycloak)$`, ops `users.json` ile aynı); configure yoktur. Alternate exchange `events` policy'siyle `unrouted`'dır.
2. **Olay türleri (şema sürümü 1).**

   | Tür | Ne zaman |
   |---|---|
   | `core.member.joined` | Kişi Member olur: `UYELER` ağacında bir Group'a girer. |
   | `core.member.left` | Kişi Member olmaktan çıkar: ağaçta Group'u kalmaz ya da hesabı Keycloak'ta silme isteği olmadan silinir. |
   | `core.yk.joined` | Kişi bir YK kökünün ağacına girer. |
   | `core.yk.left` | Kişi hiçbir YK kökünün ağacında kalmaz. |
   | `core.account.erasure_started` | core kişinin hesap silmesini başlattı (ADR-0051). Silme isteği geri alınmaz. |

   - Member ve YK, core'un üye okuma ucunun (`POST /v1/members/resolve`, ADR-0100 eki 2026-12-03) tanımıdır. YK, Privileged köklerinden son parçası `YK` olanlardır.
   - Silme sürerken kişi için `core.member.*` ve `core.yk.*` yayımlanmaz. Silme bitince de olay yoktur: servislere giden yol Erasure command'dır (ADR-0051).
   - Yeni tür eklemek ya da bir türün anlamını değiştirmek bu ADR'a ek ister. Alan eklemek şema sürümünü değiştirmez, alan çıkarmak ya da anlamını değiştirmek sürümü artırır.
3. **Zarf.** Karar 5 ve CloudEvents kuralı (olay kataloğu eki, 2026-12-04) geçerlidir. CloudEvents 1.0 yapılı JSON: `source` `https://api.yildizskylab.com` (core'un sabit, mutlak URI'si; ortama göre değişmez); `type` ters DNS (`com.yildizskylab.core.member.joined`), routing key bunun öneksiz hâli; `id` giden kutusu satırının kimliği, yeniden yayımda değişmez; `time` değişikliğin kaydedildiği an, UTC; `dataschema` `tag:yildizskylab.com,2026:schema:<routing key>:1` (RFC 4151 tag URI, son sayı şema sürümü). AMQP özellikleri: `delivery-mode 2`, `content-type application/cloudevents+json`, `message-id` = `id`, `type` = CloudEvents türü, `app-id` `core`. Gövde en çok 64 KiB'dır. Olayı doğuran isteğin izi varsa `traceparent` yazılır (ek 2026-10-26). Sözleşme core'un `asyncapi.json`'unda `send` olarak durur (katalog eki).
4. **En az veri: bildirim ve sorgu.** `data` yalnız `{"sub": "<Keycloak sub>", "version": <sayı>}`'dır. Ad, e-posta, Group yolu ve kulüp adresi olayda yoktur. Hangi ilişkinin değiştiğini türün kendisi söyler. Kişi hakkında karar veren tüketici o anki durumu core'un üye okuma ucundan sorar (`members:read`, ADR-0101). Olay bir ipucudur, karar taze okumayla verilir. Bu, Microsoft Graph'ın temel değişiklik bildiriminin kalıbıdır: bildirimde yalnız kimlik vardır, uygulama kaynağı okur.
5. **Sıra ve tekrar.**
   - Sıra garanti değildir (karar 5).
   - `version` core'un bütün kişi değişiklikleri için tek ve artan bir sayıdır. Aynı değişiklikten çıkan olaylar aynı sürümü taşır.
   - Kararını olay verisiyle veren tüketici, bir kişi için gördüğü en büyük sürümden küçük olanı atlar. core'a soran tüketicinin buna ihtiyacı yoktur.
   - Tüketici `(source, id)`'yi yan etkiyle aynı işlemde kaydeder (karar 6). İş kuralı da kendi başına tekrar güvenlidir.
6. **Olayın kaynağı.** core her kişinin ilişkilerini (Member, YK, silme sürüyor) kendi tablosunda tutar. İlişkiler değişince olay bu satırla aynı veritabanı işleminde giden kutusuna yazılır (transactional outbox). Değişikliği kim yapmış olursa olsun, core kişiyi Keycloak'tan taze okuyup kaydeder. Kişiyi okumaya şunlar götürür:
   - **core'un kendi üyelik yazımları** (panelden üye ekleme ve çıkarma, devir, süresi dolan yönetim üyeliğinin çıkarılması): kişi Keycloak yazımından önce kalıcı olarak "yeniden okunacak" diye işaretlenir, yazımdan sonra hemen okunur. Yazımdan sonraki bir çökme işareti kaybettirmez.
   - **core.keycloak olayları** (kayıt, profil ve e-posta değişikliği, admin'in kişi oluşturması, değiştirmesi ve silmesi): işaret olayın tüketim işleminde yazılır.
   - **Keycloak'ın `GROUP_MEMBERSHIP` admin olayı:** ek 2026-10-26'daki "gönderilmez" bu tür için kalkar. Sağlayıcı onu yalnız kimlikle gönderir (`resourcePath` `users/<id>/groups/<id>`); `core.keycloak`'a bağlanır ve kişiyi işaretler. Konsoldan yapılan üyelik değişikliği de böylece birkaç saniyede olay olur. `GROUP` `CREATE` ve `UPDATE` yine gönderilmez.
   - **Hesap silme isteği:** işaret istekle aynı işlemde yazılır.
   - **Saatlik tam tur (güvenlik ağı):** core `UYELER` ve YK ağaçlarını okur, kayıttan farklı olan kişileri işaretler. Keycloak'ın grup silmesi ve core'un ekip taşıması turu öne alır. İlk tur kaydı kurar ve olay yayımlamaz. Bu, Graph'ın delta sorgusunun ve Entra'nın artımlı döngüsünün yeridir.
7. **Yayın güvencesi.**
   - Yayıncı tüketiciden ayrı bir bağlantı kullanır (RabbitMQ: bir bağlantı ya yayımlar ya tüketir).
   - Publisher confirms açıktır ve her mesaj `mandatory` ile gider. Satır yalnız `basic.ack` gelince ve mesaj geri dönmemişse silinir.
   - `basic.nack`, `basic.return` (bağı ve alternate exchange'i olmayan mesaj), kopan bağlantı ve zaman aşımı satırı bırakır. Satır üstel beklemeyle (1 saniyeden en çok 5 dakikaya) yeniden denenir.
   - **Giden kutusu vazgeçmez.** Sapma 8 core'da yoktur. Bekleyen satırlar ve en eski bekleyenin yaşı core'un ortak giden kutusu metrikleridir (`skylab_outbox_pending`, `skylab_outbox_oldest_pending_seconds`; `outbox` = `core_event_outbox`, yeniden okuma işaretleri için `member_state_checks`); izleme, en eski bekleyen bir saati geçince uyarır (bütün giden kutularının eşiği).
   - Anahtar `EVENTS_PUBLISH_ENABLED` varsayılanla kapalıdır; açılması exchange ve izin kurulduktan sonradır.
8. **SkyMail tüketicisi** (ADR-0100 eki 2026-12-04).
   - `skymail.core` quorum kuyruğu `core.member.*`, `core.yk.*` ve `core.account.*`'a bağlıdır. Kendi DLQ'su ve core'un tüketicileriyle aynı gecikmeli yeniden deneme kalıbı vardır (sapma 5'i kapatan ek).
   - SkyMail'in RabbitMQ kullanıcısı (`skymail_a`, `skymail_b`; ADR-0050 gibi gece döner) yalnız kendi kuyruğunu adıyla okur (`^skymail\.core$`; DLQ ve bekleme kuyrukları dışarıda). Yalnız kendi bekleme exchange'ine (`skymail.retry`, yeniden deneme kopyaları) yazar, olay yayımlamaz ve hiçbir şey kuramaz (karar 7).
   - Elle ack verilir; olayın kaydı ve adres değişikliği tek veritabanı işlemindedir, tekrarlar elenir (karar 6). SkyMail olayın kişisi için core'a sorar ve saatlik denetimin kuralını yalnız o kişiye uygular. Saatlik denetim güvenlik ağı olarak kalır.
9. **Saklama.** ADR-0062'ye satırlar eklenir: kişi ilişki satırı (Member, YK ya da silme sürdükçe), yeniden okuma işareti (işlenince silinir), core'un giden kutusu satırı (onayda silinir).

**Sonuçlar:**
- Karar 1: `core.events` açıldı, `skymail.events` hâlâ yoktur.
- Ek 2026-10-26: `GROUP_MEMBERSHIP` artık seçilen türlerdendir. Sağlayıcının süzgeci (e-skylab-keycloak) ve `core.keycloak` bağı değişir; bağ ops topolojisiyle (ilk adım) sağlayıcıdan önce kurulur, sağlayıcı bu türü yayımlayana dek boş ve zararsızdır.
- core: giden kutusu, yayıncı, kişi ilişki kaydı, yeniden okuma işaretleri, saatlik tur ve metrikler (`docs/core-events.md`).
- ops: topoloji (`core.events`; `skymail.core`, DLQ'su ve yeniden deneme kuyruğu; bağlar, `core.keycloak`'ın `GROUP_MEMBERSHIP` bağı dahil), kullanıcılar (core'a `core.events` yazma izni, `skymail` çifti ve rotator sınıfı) ve izleme (giden kutusu yaşı).
- ADR-0062: yeni satırlar. ADR-0100 ek k.8: değişiklik olayla gelir, denetim güvenlik ağıdır.
- **Açılış sırası:** ops topolojisi ve kullanıcıları (exchange, izinler, SkyMail kullanıcısı, `skymail.core` ve bağları, `core.keycloak`'ın `GROUP_MEMBERSHIP` bağı; bağ sağlayıcı yayımlayana dek boştur) → core (anahtar kapalı) → SkyMail tüketicisi → core anahtarı açık (ilk tur, olay yok) → `GROUP_MEMBERSHIP` yayımlayan Keycloak sağlayıcısı. Böylece ilk olay geldiğinde kuyruğun tüketicisi vardır; `unrouted` ve tüketicisiz kuyruk uyarısı çalmaz.

**Endüstri uygulamasıyla karşılaştırma (bu ek).**
- **Uyanlar:**
  - Transactional outbox: olay iş kaydıyla aynı işlemde yazılır, aktarıcı başarıya kadar dener (microservices.io).
  - RabbitMQ'nun yayıncı güvencesi: publisher confirms, `mandatory` ve alternate exchange. `basic.return` `basic.ack`'ten önce gelir; alternate exchange'e giden mesaj yönlendirilmiş sayılır. Yayın ve tüketim ayrı bağlantıdadır.
  - Bildirim ve sorgu: Microsoft Graph'ın temel değişiklik bildirimi (yalnız kimlik, uygulama kaynağı okur), Fowler'ın "Event Notification" kalıbı.
  - Değişiklik bildirimi ile periyodik uzlaştırmanın birlikte kullanılması: Graph change notifications ve delta query; Entra provisioning'in artımlı döngüsü. Toplu bırakma freni Entra'nın "accidental deletions" eşiğidir (ADR-0100 eki).
  - CloudEvents 1.0 ve `source`+`id` tekilliği; idempotent consumer.
- **Sapmalar:**
  - Sapma 4 sürer: Keycloak'ın olayları (`GROUP_MEMBERSHIP` dahil) giden kutusuz ve confirms'süzdür. Kaybolan olayı saatlik tur en çok bir saatte kapatır.

**Kaynaklar:**
- microservices.io, Transactional outbox: https://microservices.io/patterns/data/transactional-outbox.html
- microservices.io, Idempotent consumer: https://microservices.io/patterns/communication-style/idempotent-consumer.html
- RabbitMQ, Consumer Acknowledgements and Publisher Confirms: https://www.rabbitmq.com/docs/confirms
- RabbitMQ, Publishers (unroutable messages): https://www.rabbitmq.com/docs/publishers
- RabbitMQ, Alternate Exchanges: https://www.rabbitmq.com/docs/ae
- RabbitMQ, Memory and Disk Alarms (ayrı yayıncı ve tüketici bağlantısı): https://www.rabbitmq.com/docs/alarms
- Microsoft Graph, change notifications: https://learn.microsoft.com/en-us/graph/change-notifications-overview
- Microsoft Graph, delta query: https://learn.microsoft.com/en-us/graph/delta-query-overview
- Microsoft Entra, how provisioning works: https://learn.microsoft.com/en-us/entra/identity/app-provisioning/how-provisioning-works
- Martin Fowler, What do you mean by "Event-Driven"?: https://martinfowler.com/articles/201701-event-driven.html
- CloudEvents 1.0: https://github.com/cloudevents/spec/blob/v1.0.2/cloudevents/spec.md
