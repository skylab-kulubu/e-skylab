---
status: accepted
---

# Servisler arası olaylar RabbitMQ'dan geçer; core orkestratördür, alan servisleri core'u bilmez

_Güncelleme (2026-11-24): Karar 3'te SkyMail alan servisi değil, ortak teslim hizmetidir; ilke aşağıdaki ekte. Karar 6'daki saklama satırları ADR-0062'ye eklendi._

_Güncelleme (2026-12-04): Olay kataloğu makinece okunur (AsyncAPI) ve CI'da denetlenir; zarf CloudEvents 1.0'ın bütün MUST kurallarına ve adlandırma ile biçim SHOULD'larına uyar (ters DNS tür, mutlak `source`), Keycloak olayları da CloudEvents'tir; gizlilik ve güvenlik bölümünün iki SHOULD'u (broker bağlantısında TLS, alan verisinin şifrelenmesi) açıktır, karar bekliyor. Değişenler: karar 1'deki "Routing key olay türüdür" cümlesi, karar 5'in zarf maddesi, karar 8'deki "biçimi korunur"; sapma 2, 3 ve 10 kapanır, sapma 4'ün zarf kısmı kapanır. Ayrıntı "olay kataloğu ve CloudEvents kuralı" ekinde._

_Güncelleme (2026-12-04): Karar 6'daki "birkaç denemeden sonra DLQ" adımı değişti: geçici hata artık broker'daki bekleme kuyruklarıyla gecikmeli yeniden denenir, sapma 5 kapandı. Karar 7 tüketici için genişledi: tüketicinin kullanıcısı kendi yeniden deneme exchange'ine yazar. Ayrıntı aşağıdaki ekte._

_Güncelleme (2026-12-04): Karar 2 (komutlar HTTP kalır) ve sapma 9'a bir istisna: SkyMail'in takma ad komutları Exchange işçisine RabbitMQ'dan gider ve adres taşımaz (claim check); sonucu olaydır. Ayrıntı ADR-0104'te._

_Güncelleme (2026-12-04): core üyelik değişikliklerini `core.events`'te yayımlar; Keycloak'ın `GROUP_MEMBERSHIP` olayı seçilen türlere girer. Ayrıntı "core üyelik değişikliklerini yayımlar" ekinde._

_Güncelleme (2026-12-04): Keycloak olayları da karar 6'nın kalıbıyla gider: Keycloak'ın veritabanında giden kutusu, publisher confirms, `mandatory`; sapma 4 kapandı. Önceki eklerdeki "Keycloak olayları giden kutusuz ve confirms'süz" cümleleri bu tarihten önceki hâli anlatır. Ayrıntı en alttaki ekte._

_Güncelleme (2026-12-07): Erasure command artık RabbitMQ'dan gider (ADR-0106): karar 2'nin listesinden çıkar, sapma 9 bu komut için kapanır. Karar 13 ve 14 istisna değildir; rıza yazımının ve kitle okumanın eşzamanlı olmasının sektördeki gerekçesi yazıldı, sapma 12 kapandı. Ayrıntı en alttaki ekte._

Bugün servisler arasında tek kalıp, OAuth client credentials'lı HTTP. Forms her cevabı kendi giden kutusundan core'a `POST /v1/forms/{formId}/responses` ile bildiriyor ve core'un yanıt koduna göre yeniden deniyor. Yani Forms core'un bilet alanını biliyor. Fatih'in ilkesi bunun tersi: core orkestratör ve ana mikroservis; Forms ve öteki servisler core'u bilmez, core onları bilir. Yakın istekler de aynı yöne itiyor:
- geri bildirim formu, form kapanınca core'un haberdar olmasını istiyor (ADR-0069);
- e-postayla kayıt core'a haber vermiyor, core 5 dakikalık eşitlemeyle yakalıyor (core-backend #270);
- Forms'a "form kapandı" için core'a özel bir uç yazdırmak ilkeye aykırı.

RabbitMQ Java döneminde vardı (`super-skylab-rabbitmq`). Tek tüketicisi Java'nın kullanıcı eşitlemesiydi. Go core'a geçişte eşitleme JIT'e döndü (ADR-0008), broker cutover'da durduruldu. Keycloak imajında `keycloak-to-rabbitmq` sağlayıcısı (exchange `keycloak.events`) kaldı. ADR-0045 ve ADR-0051 broker'ı "production'da yok, tüketicisi yok" gerekçesiyle reddetti. Eski kurulumun sorunları: elle compose, yönetim arayüzü herkese açık bir alan adında, varsayılan parola git'te, olaylarda IP ve e-posta.

Karar (Yusuf, 2026-10-20: RabbitMQ kurulur; Fatih'in ilkesiyle core orkestratördür. Karar 9 orkestratörün, 2026-10-20. Karar 10–16 Yusuf'un, 2026-10-21: ilk sürümdeki açık sorular kapandı, her biri önerilen seçenekle):

1. **Servisler arası olaylar RabbitMQ'dan geçer.** Olay "şu oldu" der ve cevap beklemez. Yayıncı tüketiciyi bilmez. Her yayıncının kendi topic exchange'i var (`forms.events`, `keycloak.events`; sonra `core.events`, `skymail.events`). Routing key olay türüdür (`forms.response.created`).
2. **Komutlar HTTP kalır.** Sonucunu bekleyen istekler olay değildir: ~~Erasure command (ADR-0051)~~ (2026-12-07'den beri RabbitMQ'dan gider, ADR-0106), posta ve bildirim gönderimi (ADR-0045, ADR-0070), Forms'ta Okuyucu kaldırma. core bunları çağırmaya devam eder.
3. **core orkestratördür; alan servisleri core'u bilmez.**
   - Kural alan servisleri içindir: Forms, SkyMail, inscribed. Bunlar core'un alan uçlarını, rollerini ve yanıt kodlarını bilmez.
   - core'un istemcileri kuralın dışındadır: ön yüzler ve BFF'ler (Account center, admin paneli, sky-app, siteler) ile etkinlik uygulamaları (Place, Guessr).
   - Ortak platform hizmetleri istisnadır: kullanıcı okuma, media, kısa link, hesap erişim kapısı. *(2026-12-07'den beri silme olayının claim check'i de: `GET /v1/account-erasures/{request_id}`, ADR-0106.)*
   - core'un sahip olduğu iki ortak kayda alan servisleri eşzamanlı çağrıyla gelir (karar 13 ve 14; gerekçe 2026-12-07 ekinde): Davet onayı yazımı (ADR-0062) ve kitle okuma (ADR-0067, ADR-0070).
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
13. **Davet onayı eşzamanlı yazılır** (Yusuf, 2026-10-21; gerekçe 2026-12-07 ekinde). Forms, Place ve Guessr rızayı core'un kaydına `POST /v1/consents` ile eşzamanlı yazar (ADR-0062). core rıza merkezidir. Rıza kaydının tek kaynağı merkez olduğu için yazım eşzamanlıdır. Rızadan doğan olayları gerekirse merkez yayımlar.
14. **Kitle gönderim anında okunur** (Yusuf, 2026-10-21; gerekçe 2026-12-07 ekinde). SkyMail kitleyi ve kişi başına izinli kanalları gönderim anında core'dan okur (ADR-0067, ADR-0070). Kopya tutulmaz, liste her zaman günceldir.
15. **ADR-0066 eki karar 10'daki 409 `registration_closed` adımı düşer** (Yusuf, 2026-10-21). Forms core'a sormaz ve core'un yanıt kodunu tanımaz. Cevap olayını yayımlar, karar core'undur.
16. **Kapalı başvuruya gelen Forms cevabı `submittedAt`'e göre ayrılır** (Yusuf, 2026-10-21).
    - Cevap kapanıştan **önce** gönderilmişse bilet yazılır, onayı kapanıştan sonra gelse bile.
    - Kapanıştan **sonra** gönderilmişse bilet yazılmaz. Cevap Forms'ta kalır, düzenleyen kişiyi panelden elle ekleyebilir.
    - `submittedAt` yoksa ya da ayrıştırılamıyorsa bilet yazılır. Bu durum geçiş dönemindeki HTTP raporu için; Fatih'e forms-backend#37'de böyle söylendi.
    - Ayrıntı ADR-0066'nın 2026-10-21 ekinde.

## Consequences

- **ADR-0051'in "message broker" reddinin dayanağı**, ADR-0071'in broker'ı production'da çalışmaya başlayınca geçerliliğini yitirir. Kararın kendisi değişmez: silme bir komuttur, her servisin onayını bekler, adresleri yalnız çağrı süresince taşır. Bu yüzden HTTP kalır. *(2026-12-07'den beri geçerli değil: Erasure command RabbitMQ'dan olay olarak gider, onaylar cevap olaylarıdır, adresler claim check'le okunur; ADR-0106.)* Aynısı ADR-0045'in RabbitMQ'lu posta reddi için geçerli: posta gönderimi bir komut olarak SkyMail'e HTTP ile gider.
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
4. ~~**Keycloak olayları CloudEvents değil, giden kutusuz ve confirms'süz.** Kayıp periyodik eşitlemeyle kapanır.~~ *Kapandı: CloudEvents kısmı olay kataloğu ekiyle, giden kutusu ve confirms kısmı "Keycloak olayları giden kutusundan" ekiyle (Yusuf, 2026-12-04).*
5. ~~**Gecikmeli yeniden deneme kuyruğu yok.** Süreç içinde birkaç deneme, sonra DLQ ve elle geri alma.~~ *Kapandı (Yusuf, 2026-12-04); bkz. aşağıdaki ek.*
6. **Broker tarafında tekrar eleme yok** (Service Bus'ta var). Tekrar eleme tüketicide.
7. **Topolojiyi ops kurar, kütüphaneler kurmaz.** Servis kullanıcılarına configure izni verilmez.
8. **Giden kutusu 7 gün sonra vazgeçer** (Forms'un bugünkü davranışı). Kalıpta aktarıcı başarıya kadar dener. Arayı günlük çekme kapatır.
9. **Komutlar broker'dan geçmez.** Microsoft rehberi zamansal bağımlılığı azaltmak için asenkron komut mesajlarını da önerir. Bizde komutun sonucu bekleniyor, silme komutundaki adres kalıcı bir kopyaya (kuyruk, DLQ) yazılmamalı (ADR-0051). *Daraldı (Yusuf, 2026-12-07): Erasure command broker'dan gider (ADR-0106); sapma posta ve bildirim gönderimi ile Okuyucu kaldırma için sürer.*
10. **Şema kaydı ve AsyncAPI kataloğu yok.** Sözleşme bu ADR'da, SPEC'te ve kodda. Makinece okunur katalog sonraki adım.
11. **Tek broker örneği tek arıza noktası.** Kesintide yayın giden kutusunda bekler (2026-12-04'ten beri Keycloak'ınki de), tüketiciler yeniden bağlanır.
12. ~~**İki alan servisi çağrısı core'a gider** (karar 13 ve 14): Forms'un rıza yazımı ve SkyMail'in kitle okuması. Saf olay mimarisinde ikisi de olayla yapılırdı (rıza olayı, kitlenin olayla beslenen kopyası). Rızada kaydın tek kaynakta hemen yazılması, kitlede güncellik için eşzamanlı çağrı seçildi.~~ *Kapandı (Yusuf, 2026-12-07): eşzamanlı çağrı bu iki iş için sektörün önerdiği yoldur; bkz. 2026-12-07 eki.*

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
- **Kitle okuma (karar 14)** form yanıtlayanlarını da kapsar. SkyMail kitleyi core'dan okur, core yanıtlayanları Forms'tan okur.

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

## Ek (2026-12-04): olay kataloğu (AsyncAPI) ve CloudEvents kuralı

Karar (Yusuf, 2026-12-04: RabbitMQ sektörle tam uyumlu olur, zorunlu olmayan sapmaya da göz yumulmaz; RabbitMQ uyum denetimi S9). Karar 1–16 ve önceki ekler, aşağıda değişenler dışında, aynen geçerlidir.

1. **Katalog makinece okunur: AsyncAPI 3.0, sözleşme yayıncının deposunda.**
   - Her yayıncı gönderdiğini kendi deposunda bir AsyncAPI belgesiyle taşır (`asyncapi.json`; kanal, AMQP bağları, başlık ve gövde şemaları, her mesaj için en az bir örnek): Keycloak `e-skylab-keycloak/rabbitmq-provider/asyncapi.json`, core `core-backend/asyncapi.json` (`core.events` buraya `send` olarak girer). Forms'un belgesi Fatih deposuna alana kadar e-skylab `docs/events/forms.asyncapi.json`'dadır.
   - Tüketici okuduğunu kendi belgesinde `receive` olarak yazar; şeması yalnız okuduğu alanlardır (core: `core.keycloak`, `core.forms`, DLQ'ları).
   - e-skylab `docs/events/README.md` dizindir: exchange'ler, sahipleri, belgeleri, kuyruklar, `dlx` ve DLQ'lar, `unrouted` alternate exchange'i, zarf kuralı.
   - Belge JSON'dur: Go ve Java testleri ek kütüphanesiz okur.
   - **Denetim.** CI'da her belge resmi AsyncAPI ayrıştırıcısıyla (`@asyncapi/parser`), her örnek başlık ve gövde şemasına ve aşağıdaki zarf kuralına karşı doğrulanır; gönderilen olayın `dataschema`'sı verinin JSON Schema'sının `$id`'sidir, tüketicinin şeması `$id` taşımaz (`$id` yayıncının şemasınındır). Denetleyici e-skylab `tools/asyncapi`'de kanoniktir, ürünlerde bayt bayt kopyası vardır (paketler lockfile'da sabit, ürüne bağımlılık eklenmez). Dependabot yalnız kanonik kopyayı izler, ürün kopyaları onunla birlikte güncellenir; gece işi aynılığı denetler. ADR-0064'ün "yalnız `@skylab-kulubu/*`" Dependabot kuralı skylcn-ui kullanan depoların ürün bağımlılıkları içindir; CI araçları kapsamı dışındadır. Üreticinin testi örnekleri kendi koduyla birebir üretir. Belge, kod ve test aynı PR'da değişir.
   - **Tüketici sözleşmesi (consumer-driven).** Tüketicinin `receive` şeması onun sözleşmesidir. e-skylab `docs/events/contracts.json` hangi yayıncının hangi tüketiciye gittiğini, belgeleri depo + yol + SHA-256 ile yazar. `tools/asyncapi/contracts.cjs` iki yönü denetler: her yayıncı örneği tüketicinin şemasına, her tüketici örneği yayıncının şemasına (yayıncının daralttığı bir enum ya da zorunlu kıldığı alan böyle yakalanır). Tüketici yalnız aldığı türlerle sözleşir: hiçbir tüketicinin almadığı yayın uyarıdır, hata değil (ek 2026-12-04: AsyncAPI'de alıcısız `send` meşrudur; SkyMail'in arka ucu ile Exchange işçisi birbirinin yayıncısı ve tüketicisi olarak listelenir, ad alanları ortak `skymail`). Belgeler deposunun main'inden okunur, özet farklıysa kırmızıdır; main'de henüz yoksa uyarıdır (ilk kurulum). e-skylab'ın her PR'ında, her gece ve elle koşar; gece işi ayrıca tüketicinin yayıncı kopyalarının özetini yayıncının main'iyle ve ürünlerdeki denetleyici kopyalarını bu depoyla karşılaştırır.
   - **Yayıncının PR'ı tüketiciye karşı sınanır** (Pact'ın can-i-deploy karşılığı): yayıncı kendi CI'ında e-skylab'ın `event-contract` eylemini, e-skylab main'indeki bir commit'in tam SHA'sına sabitleyerek, aday belgesiyle çağırır; aday, tüketicilerin main'deki şemalarına karşı iki yönde denetlenir. Yeni tüketici `contracts.json`'a girince yayıncıların sabiti güncellenir. Keycloak'ın `static` işi bunu yapar.
   - Tüketicinin çözücü testi yayıncı belgelerinin kopyasıyla koşar (core: `contracts/`); kopyanın özeti çevrimdışı, manifestteki SHA-256 ile karşılaştırılır. Pact yerine bu kalıp seçildi: Pact'ın mesaj sözleşmesi bir broker hizmeti ve her dile (Java, Go, .NET) kütüphane ister; şema ve örnek zaten AsyncAPI'de, aynı doğrulama ek hizmetsiz yapılır.
2. **Zarf kuralı: CloudEvents 1.0, MUST'lar ve adlandırma ile biçim SHOULD'ları birlikte** (gizlilik ve güvenlik SHOULD'ları için aşağıdaki "açık" maddesi).
   - `type`: ters DNS, `com.yildizskylab.<servis>.<kayıt>.<olay>`, küçük harf (`com.yildizskylab.forms.response.created`, `com.yildizskylab.keycloak.admin.user.update`).
   - **Routing key türün `com.yildizskylab.` öneksiz hâlidir** (`forms.response.created`); karar 1'deki "Routing key olay türüdür" cümlesi böyle okunur. Topoloji bağları ve kullanıcıların yazma önekleri (karar 7) değişmez. Keycloak'ın routing key'i sağlayıcının kendi biçimidir (`KK.EVENT.…`): realm ve istemci bağ için gerekir.
   - `source`: yayıncının sabit, mutlak URI'si; ortama göre değişmez (ortamların broker'ı ayrıdır, karar 10). Forms `https://forms.yildizskylab.com`, core `https://api.yildizskylab.com`, Keycloak realm'in issuer'ı `https://e.yildizskylab.com/realms/<realm>`.
   - `id` yayıncı kapsamında tekildir ve yeniden yayımda değişmez (karar 5). `time` RFC 3339, UTC, her olayda yazılır. `datacontenttype` `application/json`.
   - `dataschema` her olayda yazılır: `tag:yildizskylab.com,2026:schema:<öneksiz tür>:<sürüm>` (RFC 4151 tag URI; son sayı şema sürümüdür ve belgedeki JSON Schema'nın `$id`'si aynı değerdir). Eski `urn:skylab:schema:…` kayıtlı olmayan bir URN ad alanıydı (RFC 8141).
   - `subject` isteğe bağlıdır; konulursa `<kayıt>/<id>` ya da iç içe `<kayıt>/<id>/<alt kayıt>/<id>` (`users/<id>`, `groups/<id>`; Keycloak `GROUP_MEMBERSHIP` gelince `users/<id>/groups/<id>`).
   - **Kip, CloudEvents AMQP bağlamasının iki kipinden biridir:** yapılı kip (content-type `application/cloudevents+json`, öznitelikler ve `data` gövdede) ya da ikili kip (öznitelikler `cloudEvents_<ad>` başlıkları, gövde veri, content-type `datacontenttype`; `content-encoding` yalnız gzip gibi bir içerik kodlaması uygulanınca yazılır). `cloudEvents_` ayracı bağlamanın ana metnindendir (1.0.3-wip): yayımlanmış v1.0.2 yalnız `cloudEvents:`'u yazar, ana metin ikisini de kabul eder ve JMS uyumu için `_`'yi önerir; tüketici ikisini de okur. Tüketici iki kipi de okur (bağlama: her uygulama iki kipi desteklemeli). Karar 5'teki "yalnız yapılı mod" cümlesi böyle değişir.
   - **AMQP 0-9-1 (sapma 2).** RabbitMQ 4, 0-9-1 mesajının `content-type`'ını AMQP 1.0 `properties.content-type`'a, adı `x-` ile başlamayan ve değeri dizi ya da tablo olmayan başlıklarını `application-properties`'e çevirir (`x-` ile başlayanlar `message-annotations`'a gider); bağlamanın öznitelikleri koyduğu yerler bunlardır. Bu yüzden öznitelik başlıklarının adı `x-` ile başlamaz, değeri dizedir. 0-9-1 başlığının 256 bayt ve üstü dize değeri AMQP 1.0'da `binary` olur (altındaki `string`); bağlama String özniteliği `string` ister, bu yüzden her öznitelik başlığı 256 baytın altındadır (denetleyici sınar). Ters yönde 256 baytı aşan AMQP 1.0 `message-id`'si 0-9-1'de `x-message-id` başlığına düşer; olay kimlikleri en çok 255 bayttır. AMQP 1.0 tüketicisi mesajları bağlamaya uygun görür.
3. **Keycloak (karar 8 değişir).** Sağlayıcı 3.4.0 her olayı ikili kipte bir CloudEvent olarak yayımlar: gövde (kimliklerden oluşan Keycloak JSON'u) aynı kalır; `cloudEvents_id` Keycloak'ın olay kimliği, `source` realm issuer'ı, `type` `com.yildizskylab.keycloak.<tür>` ya da `….admin.<kaynak>.<işlem>`, `subject` `users/<id>` ya da `resourcePath`. Giden kutusu ve publisher confirms yokluğu (sapma 4'ün kalan kısmı) sürer.
4. **`core.events`** ilk sürümünden bu kuralla çıkar: `source` `https://api.yildizskylab.com`, tür `com.yildizskylab.core.member.joined` (routing key `core.member.joined`), `dataschema` `tag:yildizskylab.com,2026:schema:core.member.joined:1`, belge core'un `asyncapi.json`'u. Yeni olduğu için geçiş gerekmez.
5. **Geçiş.** Tür ve kaynak adı üretici ile tüketiciyi birlikte kırar. Gün sayılan bir uyumluluk penceresi yerine birlikte yayın:
   1. core iki adı da okur: Forms'un eski `source`'u (`/forms`), türleri (`forms.response.created`…) ve `urn:skylab:schema:…`, Keycloak'ın başlıksız gövdesi (`source` `/keycloak`). Bu sürüm tek başına bir şeyi değiştirmez.
   2. Keycloak 3.4.0'ın yayın sırası serbesttir: gövde değişmez, 1'den önceki core başlıkları yok sayar. Forms'un yeni adlı yayını yalnız 1'den sonra çıkar; Forms adımı Fatih'indir. Giden kutusu satırı yazıldığı zarfı taşır, yeniden deneme (gecikmeli yeniden deneme kopyası dahil) iki adı karıştırmaz.
   3. `core.forms`, `core.keycloak`, DLQ'ları, bekleme kuyrukları ve Forms'un giden kutusunda eski adlı mesaj kalmayınca core eski okumayı kaldırır. Ölçü core'un sayacıdır (`skylab_events_legacy_envelope_total{queue}` bir süre artmaz) ve kuyrukların boş olması; yayın günlüğü bunu yazar.
   - Tekrar eleme `(source, id)` üzerindedir: geçişin iki yanında aynı olayın iki kez gelmesi giden kutusu zarfı sabit tuttuğu için olmaz; olsa da işleyiciler tekrar güvenlidir (karar 6).

**Sonuçlar:**
- Sapma 2 (AMQP bağlaması 1.0 içindir), sapma 3 (ters DNS önek yok) ve sapma 10 (katalog yok) kapanır. Sapma 4'ün "Keycloak olayları CloudEvents değil" kısmı kapanır; giden kutusuz ve confirms'süz yayın sürer.
- Aynı günün `core.events` eki zarfını bu ekin kuralıyla yazar (mutlak `source` `https://api.yildizskylab.com`, ters DNS tür `com.yildizskylab.core.member.joined`, `tag:yildizskylab.com,2026:schema:` dataschema) ve sözleşmesini core'un `asyncapi.json`'unda `send` olarak tutar; sapma 10'u sürdürmez.
- CONTEXT "Integration event" buna göre düzeltildi.
- e-skylab-keycloak: sağlayıcı 3.4.0, `asyncapi.json`, sözleşme testi, CI denetimi. core-backend: iki kipi ve iki adı okuyan çözücü, `asyncapi.json`, örnek testi, CI denetimi. Forms (Fatih'e not): `source`, `type` ve `dataschema` yeni adlarla; routing key aynı. ops: topoloji ve kullanıcı izinleri değişmez.

**Endüstri uygulamasıyla karşılaştırma (bu ek).**
- **Uyanlar:**
  - CloudEvents 1.0'ın bütün MUST kuralları ve adlandırma ile biçim SHOULD'ları: ters DNS önekli `type`, mutlak `source` (RECOMMENDED), RFC 3339 `time`, URI `dataschema`, `source`+`id` tekilliği; bağlam özniteliklerinde hassas bilgi yok (yalnız kimlikler, karar 5).
  - CloudEvents AMQP bağlaması: iki kip, alıcının kipi content-type'tan ayırması, `cloudEvents_` öneki (bağlamanın ana metninde JMS uyumu için önerilen ayraç).
  - AsyncAPI 3.0 ile her uygulamanın kendi gönderdiğini ve aldığını belgelemesi, AMQP binding (exchange, kuyruk, teslim kipi), sözleşmenin üreticinin deposunda durması ve merkezde yalnız dizin tutulması (EventCatalog, Backstage API kataloğu kalıbı).
  - Örneklerin CI'da şemaya karşı denetlenmesi; üreticinin örneği kendi koduyla üretmesi ve tüketicinin örneği kendi çözücüsünden geçirmesi (consumer-driven contract testi).
  - RFC 4151 tag URI: alan adı sahibinin kayıtsız, kalıcı tanımlayıcısı.
  - Azure Event Grid CloudEvents 1.0 şemasını doğrudan kullanır (ADR-0071 ana metnindeki gibi).
- **Açık, karar bekliyor (Yusuf):** CloudEvents'in gizlilik ve güvenlik bölümünün iki SHOULD'u.
  - Bağlama düzeyinde güvenlik ("Protocol level security SHOULD be employed"): broker bağlantısında TLS. Bugün iç ağda TLS yok, karar 7 onu ikinci sunucuya bağlıyor.
  - Alan verisinin şifrelenmesi ("Domain specific event data SHOULD be encrypted"): olay verisi yalnız kimlik taşır (karar 5), ama şifreli değil.
- **Sapmalar:**
  - `cloudEvents_` ayracı yayımlanmış v1.0.2 bağlamasında yok (orada `cloudEvents:`); bağlamanın ana metnine göre seçildi. Tüketici ikisini de okur.
  - Forms'un belgesi geçici olarak üreticinin deposunda değil, e-skylab'dadır (forms-backend Fatih'in). Fatih taşıyınca kapanır.
  - Geçişin 3. adımına kadar core eski adları da okur.
  - Sapma 4'ün kalanı (Keycloak'ta giden kutusu ve confirms yok) ve sapma 1, 5, 6, 7, 8, 9, 11, 12, 13 bu ekin konusu değildir.

**Kaynaklar:**
- CloudEvents 1.0: https://github.com/cloudevents/spec/blob/v1.0.2/cloudevents/spec.md
- CloudEvents AMQP Protocol Binding: https://github.com/cloudevents/spec/blob/main/cloudevents/bindings/amqp-protocol-binding.md
- RabbitMQ, AMQP 0-9-1 ile AMQP 1.0 arasında dönüşüm: https://www.rabbitmq.com/docs/conversions
- AsyncAPI 3.0: https://www.asyncapi.com/docs/reference/specification/v3.0.0
- AsyncAPI AMQP bindings: https://github.com/asyncapi/bindings/tree/master/amqp
- RFC 4151, The 'tag' URI Scheme: https://www.rfc-editor.org/rfc/rfc4151
- RFC 8141, Uniform Resource Names: https://www.rfc-editor.org/rfc/rfc8141

## Ek (2026-12-04): Geçici hata gecikmeli yeniden denenir; sapma 5 kapanır

Karar (Yusuf, 2026-12-04: RabbitMQ işleri sektörle tam uyumlu olur). Karar 1–16 aynen geçerlidir. Bu ek karar 6'daki "birkaç denemeden sonra mesaj DLQ'ya gider" adımını değiştirir.

- **İki kademe.** Tüketici geçici hatayı (veritabanı, karşı servisin 5xx'i ya da 429'u) önce süreç içinde kısa aralıkla dener (core: 1 ve 5 saniye). Geçmezse mesaj broker'da bekler: kopyası kuyruğun sıradaki bekleme kuyruğuna gider, aslı ancak broker kopyayı onaylayınca ack'lenir. Kalıcı hata (okunamayan zarf, tanınmayan şema sürümü, doğrulamadan geçmeyen veri) eskisi gibi hemen DLQ'ya gider.
- **Bekleme kuyrukları.** Her tüketici kuyruğunun tüketicisiz quorum bekleme kuyrukları vardır: `<kuyruk>.retry.<süre>` (core: 10 saniye, 1, 10 ve 60 dakika). Süre kuyruğun kendi TTL'idir ve adında yazar; süre değişirse yeni kuyruk açılır. Süresi dolan mesaj at-least-once dead-letter ile ana kuyruğa döner. Dördü de geçerse sonraki geçici hata DLQ'ya gider: ilk hatadan yaklaşık bir saat on bir dakika sonra.
- **Yol.** Kopya servisin kendi yeniden deneme exchange'inden geçer (core: `core.retry`, direct). Bekleme kuyruğu mesajı ana kuyruğa aynı exchange'den, kuyruğun adıyla döndürür. Tüketicinin kullanıcısı yalnız bu exchange'e yazar; karar 7'deki "yalnız kendi kuyruğunu okur" kuralı tüketici için bu kadar genişler. Topolojiyi yine ops kurar (sapma 7).
- **Sayım başlıkta.** Kopya kaçıncı gecikmeli deneme olduğunu kendi başlığında taşır (`skylab-retry-count`), ilk yayımlandığı routing key'i de (`skylab-retry-routing-key`; Keycloak olaylarında realm oradadır). Tüketici sayıyı yalnız yeniden deneme exchange'inden dönen teslimde okur: yayıncının koyduğu başlık sayılmaz, ops'un DLQ'dan geri aldığı mesaj baştan başlar.
- **Tekrar.** Kopya aynı olaydır (aynı `id`). Onayla ack arasında bir çökme iki kopya bırakır; tüketicinin olay kimliği kaydı (karar 6) ikincisini eler.
- **Kopya bir yere gidemezse** (bekleme kuyruğu yok, dolu, izin yok, broker cevap vermiyor) mesaj kaybolmaz, DLQ'ya gider ve neden loga yazılır. DLQ'nun izlenmesi ve elle geri alınması değişmez.
- **Sıra.** Bekleyen bir olayı aynı kaydın sonraki olayı geçebilir. Karar 5'te sıra zaten garanti değildir; tüketici `version`'a bakar.
- **Saklama.** Mesaj bekleme kuyruğunda en çok bir saat kalır (ana kuyruk doluysa ana kuyruğa dönebilene dek) ve yalnız kimlik taşır (karar 5). Karar 6'daki saklama satırları değişmez.

**Endüstri uygulamasıyla karşılaştırma (bu ek).**
- **Uyan:** NServiceBus'ın recoverability'si ve MassTransit'in delayed redelivery'si: önce anında yeniden deneme, sonra gecikmeli yeniden deneme, en son hata kuyruğu. Gecikme RabbitMQ'nun kendi TTL ve dead-letter özellikleriyle, süre başına bir kuyrukla kurulur (NServiceBus'ın RabbitMQ taşıyıcısı da gecikmeyi TTL'li kuyruklarla kurar); kuyruk başına tek TTL olduğu için öndeki mesaj arkadakini bekletmez. delayed-message eklentisi kullanılmaz. Kopya onaylanmadan aslı ack'lenmez (RabbitMQ güvenilirlik rehberi: publisher confirms ve elle ack). Kopyalar tüketicinin bağlantısından ayrı bir bağlantıdan yayımlanır: RabbitMQ kaynak alarmında yayımlayan bağlantıyı durdurur, tüketen bağlantı ack vermeye devam etmeli.
- **Sapma 5 kapanır.** Yeni sapma yok.

Kaynaklar: RabbitMQ dead lettering https://www.rabbitmq.com/docs/dlx · RabbitMQ TTL https://www.rabbitmq.com/docs/ttl · RabbitMQ reliability https://www.rabbitmq.com/docs/reliability · RabbitMQ alarms https://www.rabbitmq.com/docs/alarms · NServiceBus recoverability https://docs.particular.net/nservicebus/recoverability/ · MassTransit exceptions and redelivery https://masstransit.io/documentation/concepts/exceptions

## Ek (2026-12-04): core üyelik değişikliklerini `core.events`'te yayımlar

Karar (Yusuf, 2026-12-04; RabbitMQ uyum denetimi S3). RabbitMQ kullanımı sektörle tam uyumlu olur; zorunlu olmayan sapma kalmaz. SkyMail kulüpten ve YK'dan çıkışı bugün core'u yoklayarak öğreniyor (ADR-0100 ek k.8). Sektörde bu bir değişiklik bildirimidir, periyodik uzlaştırma yalnız güvenlik ağıdır. Üyeliği core yönetir (karar 3), bu yüzden değişikliği de core yayımlar. Karar 1–16 ve önceki ekler aynen geçerlidir; karar 1'deki `core.events` bu ekle açılır.

1. **Exchange.** `core.events`, topic ve durable; routing key olay türünün `com.yildizskylab.` öneksiz hâlidir (`core.member.joined`). Exchange'i ops kurar (karar 4 ve 7). core'un RabbitMQ kullanıcısı `core.events`'e yalnız `core.` önekli anahtarla yazar (yazma izni `^core\.(events|retry)$`); başka bir yayıncının exchange'ine yazamaz. Okuma izni yalnız tükettiği iki kuyruktur (`^core\.(forms|keycloak)$`, ops `users.json` ile aynı; ADR-0106 ile üçüncüsü `core.erasure`); configure yoktur. Alternate exchange `events` policy'siyle `unrouted`'dır.
2. **Olay türleri (şema sürümü 1).**

   | Tür | Ne zaman |
   |---|---|
   | `core.member.joined` | Kişi Member olur: `UYELER` ağacında bir Group'a girer. |
   | `core.member.left` | Kişi Member olmaktan çıkar: ağaçta Group'u kalmaz ya da hesabı Keycloak'ta silme isteği olmadan silinir. |
   | `core.yk.joined` | Kişi bir YK kökünün ağacına girer. |
   | `core.yk.left` | Kişi hiçbir YK kökünün ağacında kalmaz. |
   | `core.account.erasure_started` | core kişinin hesap silmesini başlattı (ADR-0051). Silme isteği geri alınmaz. |
   | `core.account.disabled` | core'un kaydettiği kişinin (Member, YK) hesabı Keycloak'ta kapatıldı (`enabled` false). |
   | `core.account.enabled` | core'un kapalı kaydettiği hesap yeniden açıldı. |

   - Member ve YK, core'un üye okuma ucunun (`POST /v1/members/resolve`, ADR-0100 eki 2026-12-03) tanımıdır. YK, Privileged köklerinden son parçası `YK` olanlardır.
   - Silme sürerken kişi için `core.member.*` ve `core.yk.*` yayımlanmaz. Silme bitince de olay yoktur: servislere giden yol Erasure command'dır (ADR-0051; 2026-12-07'den beri o da `core.events`'te `core.account.erasure_requested` olayıdır, ADR-0106).
   - **Hesabın kapanıp açılması (2026-12-04, sonradan eklendi).** Kalıp Microsoft Entra'nın sürekli erişim değerlendirmesidir (CAE): kaynak "kullanıcı devre dışı" kritik olayını hemen yayımlar, kaynak sunucu token ömrünü beklemeden reddeder; periyodik karşılaştırma güvenlik ağıdır. Servisler token'ı yerelde doğruladığı için kapatılan hesap, elindeki access token süresi dolana dek (en çok 300 sn) geçerdi.
     - Yalnız core'un kaydettiği kişi için (karar 6'daki satır): ilişkisi olmayan hesap için olay yok. Satırı olmayan kişi "açık" sayılır; kapalı hesapla ilk kez kaydedilen kişi `core.member.joined` ile birlikte `core.account.disabled` alır.
     - `core.account.disabled` yalnız satırı kalan kişiye gider: hesabı kapatılırken bütün ilişkilerini bırakan kişi yalnız `core.member.left` / `core.yk.left` alır. `core.account.enabled`, kapalı kaydedilmiş hesap açılınca her zaman gider, kişi aynı anda ilişkisini bıraksa da.
     - Hesabı kapalıyken bütün ilişkilerini bırakan kişinin satırı silinir; hesap sonra açılırsa olay gitmez (core onu artık kaydetmez). Engel tutan tüketici kişi geri dönünce (`core.member.joined`, `core.yk.joined`) hesabı da core'a sorar; böylece engel geride kalmaz.
     - Bu ekten önce kaydedilen satırlar "açık" okunur: yayından sonraki ilk saatlik tur zaten kapalı hesapları işaretler ve `core.account.disabled` bir kez gider.
     - Silme sürerken ikisi de yayımlanmaz: silme hesabı zaten kapatır (ADR-0051), `core.account.erasure_started` yerini tutar.
     - Keycloak'ın geçici kilidi (brute force) kapsam dışıdır: hesap `enabled` kalır, token zaten verilmez.
     - Kaynak karar 6'daki yollardır: Keycloak'ın admin `USER` olayı (konsol, kcadm, Admin REST), core'un kendi açma/kapama yazımı (önce ve sonra kalıcı işaret) ve saatlik tur (Group üye listesi `enabled`'ı taşır; kaçan olayı yakalar).
     - Keycloak'ın kalıcı kilidi (brute force, permanent lockout) hesabı admin olayı üretmeden kapatır: yalnız saatlik turda yakalanır, olay en çok bir saat gecikir. Kabul edilen sapma: CAE kaynağı her kapatmayı hemen yayımlar.
     - Olay ipucudur (madde 4): tüketici core'a sorar, karar o anki cevaptır; sıra önemsizdir.
   - Yeni tür eklemek ya da bir türün anlamını değiştirmek bu ADR'a ek ister. Alan eklemek şema sürümünü değiştirmez, alan çıkarmak ya da anlamını değiştirmek sürümü artırır.
3. **Zarf.** Karar 5 ve CloudEvents kuralı (olay kataloğu eki, 2026-12-04) geçerlidir. CloudEvents 1.0 yapılı JSON: `source` `https://api.yildizskylab.com` (core'un sabit, mutlak URI'si; ortama göre değişmez); `type` ters DNS (`com.yildizskylab.core.member.joined`), routing key bunun öneksiz hâli; `id` giden kutusu satırının kimliği, yeniden yayımda değişmez; `time` değişikliğin kaydedildiği an, UTC; `dataschema` `tag:yildizskylab.com,2026:schema:<routing key>:1` (RFC 4151 tag URI, son sayı şema sürümü). AMQP özellikleri: `delivery-mode 2`, `content-type application/cloudevents+json`, `message-id` = `id`, `type` = CloudEvents türü, `app-id` `core`. Gövde en çok 64 KiB'dır. Olayı doğuran isteğin izi varsa `traceparent` yazılır (ek 2026-10-26). Sözleşme core'un `asyncapi.json`'unda `send` olarak durur (katalog eki).
4. **En az veri: bildirim ve sorgu.** `data` yalnız `{"sub": "<Keycloak sub>", "version": <sayı>}`'dır (`core.account.erasure_requested`'ta `request_id` ve `sub`, sürümsüz; ADR-0106 sapma 8). Ad, e-posta, Group yolu ve kulüp adresi olayda yoktur. Hangi ilişkinin değiştiğini türün kendisi söyler. Kişi hakkında karar veren tüketici o anki durumu core'un üye okuma ucundan sorar (`members:read`, ADR-0101). Olay bir ipucudur, karar taze okumayla verilir. Bu, Microsoft Graph'ın temel değişiklik bildiriminin kalıbıdır: bildirimde yalnız kimlik vardır, uygulama kaynağı okur.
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
   - SkyMail'in RabbitMQ kullanıcısı (`skymail_a`, `skymail_b`; ADR-0050 gibi gece döner) yalnız kendi kuyruğunu adıyla okur (`^skymail\.core$`; DLQ ve bekleme kuyrukları dışarıda). Yalnız kendi bekleme exchange'ine (`skymail.retry`, yeniden deneme kopyaları) yazar, olay yayımlamaz ve hiçbir şey kuramaz (karar 7). *(ADR-0106 ile `skymail.events`'e yalnız `skymail.account.erasure_completed` yazar.)*
   - Elle ack verilir; olayın kaydı ve adres değişikliği tek veritabanı işlemindedir, tekrarlar elenir (karar 6). SkyMail olayın kişisi için core'a sorar ve saatlik denetimin kuralını yalnız o kişiye uygular. Saatlik denetim güvenlik ağı olarak kalır.
8a. **SkyNotify tüketicisi** (2026-12-04, sonradan eklendi; skynotify-backend#180).
   - `skynotify.core` quorum kuyruğu yalnız `core.account.*`'a bağlıdır; kendi DLQ'su, bekleme kuyrukları ve bekleme exchange'i (`skynotify.retry`) SkyMail'inkiyle aynı kalıptadır. Kullanıcısı (`skynotify` çifti) yalnız kendi kuyruğunu okur, yalnız `skynotify.retry`'a yazar, olay yayımlamaz ve hiçbir şey kuramaz (karar 7). *(ADR-0106 ile `skynotify.events`'e yalnız `skynotify.account.erasure_completed` yazar.)*
   - `core.account.erasure_started` kişiyi SkyNotify'ın `/v1` kapısında engeller: kişinin `sub`'ının SHA-256'sı `account_blocks`'a, olayın `(source, id)` kaydıyla (`consumed_events`, 30 gün) aynı işlemde yazılır; `sub`'ın kendisi saklanmaz. Silme engeli kalıcıdır. Erasure command da kişiyi engeller; hangisi önce gelirse.
   - Henüz işlemediği `core.account` türleri (`disabled`, `enabled`) ack'lenip sayılır; bağ değişmeden sonra işlenebilir.
   - Kapı ortak Redis'ten kendi kaydına bayrakla geçer (`ACCOUNT_ACCESS_GATE_SOURCE` `redis` → `compare` → `postgres`). Silme komutunda kayıt yoksa SkyNotify core'a sorar (`members:read`, SkyMail gibi; madde 4).
9. **Saklama.** ADR-0062'ye satırlar eklenir: kişi ilişki satırı (Member, YK ya da silme sürdükçe), yeniden okuma işareti (işlenince silinir), core'un giden kutusu satırı (onayda silinir).

**Sonuçlar:**
- Karar 1: `core.events` açıldı, `skymail.events` hâlâ yoktur.
- Ek 2026-10-26: `GROUP_MEMBERSHIP` artık seçilen türlerdendir. Sağlayıcının süzgeci (e-skylab-keycloak) ve `core.keycloak` bağı değişir; bağ ops topolojisiyle (ilk adım) sağlayıcıdan önce kurulur, sağlayıcı bu türü yayımlayana dek boş ve zararsızdır.
- core: giden kutusu, yayıncı, kişi ilişki kaydı, yeniden okuma işaretleri, saatlik tur ve metrikler (`docs/core-events.md`). Hesabın kapanıp açılması: `member_states.disabled` (core-backend#555).
- SkyMail: `core.account.disabled|enabled`'da kişiyi core'a sorup `/v1` kapısında engeller ya da engelini kaldırır; silme engeli kalıcıdır ve onu ezer (skymail-backend#36). Yeni bağ gerekmez: `skymail.core` `core.account.*`'a bağlıdır (madde 8).
- SkyNotify: `skynotify.core` tüketicisi ve kendi engel kaydı (madde 8a, skynotify-backend#180); sözleşmesi `docs/events/contracts.json`'da.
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

## Ek (2026-12-04): Keycloak olayları giden kutusundan, publisher confirms ile; sapma 4 kapanır

Karar (Yusuf, 2026-12-04: RabbitMQ sektörle tam uyumlu olur, zorunlu olmayan sapma da düzeltilir). Karar 1–16 ve önceki ekler aynen geçerlidir. Bu ek karar 6'nın yayıncı kuralını (giden kutusu, publisher confirms, onayda silme) Keycloak'a da uygular. Bugüne dek Keycloak sağlayıcısı olayı commit'ten sonra bellekteki bir kuyruktan, onaysız yayımlıyordu: en çok bir kez; kaçanı core'un eşitleme turu kapatıyordu.

1. **Giden kutusu Keycloak'ın veritabanındadır.** Sağlayıcı (`keycloak-to-rabbitmq` 3.6.0) katalogdaki olayı, onu doğuran Keycloak işleminde, işlemin JDBC bağlantısında tek `INSERT` ile `SKY_EVENT_OUTBOX` tablosuna yazar. Kayıt, e-posta ya da profil değişikliği, Admin API yazımı commit olursa olay da olur; geri alınırsa olay da gider. Tablo sağlayıcının Liquibase değişiklik setidir; Keycloak açılışta kendi göç adımında uygular (`JpaEntityProvider`). Satır mesajın kendisidir: yalnız kimlikler (karar 5).
2. **Giriş giden kutusuna yazmaz.** `LOGIN` katalogda değildir; yazan işlemler kayıt, e-posta ve profil değişikliği, hesap silme ve Admin API'nin kullanıcı, grup silme ve üyelik yazımlarıdır.
3. **Yazım başarısızsa iş de geri alınır.** Sağlayıcı işlemi geri alınacak diye işaretler; Keycloak isteğin sonunda commit yerine geri alır. Değişiklik olaysız kalmaz. Keycloak'ın olay oluşturucuları dinleyicinin hatasını yakaladığı için hata isteğin yanıtına yansımayabilir; satır (ERROR) ve sayaçla görünür. Veritabanı kapalıyken Keycloak zaten çalışmaz.
4. **Aktarıcı.** Keycloak düğümü başına bir arka plan iş parçacığı. Commit'ten sonra uyandırılır, ayrıca birkaç saniyede bir bakar. Zamanı gelen satırları bir veritabanı işleminde alır (`FOR UPDATE SKIP LOCKED`: iki düğüm aynı satırı aynı anda yayımlamaz), tek confirm kanalında art arda yayımlar (kalıcı, `mandatory`), onayları sınırlı süre bekler; `basic.ack` alan ve geri dönmeyen satırı aynı işlemde siler, ötekini 1 saniyeden ikiye katlanarak en çok 5 dakika sonraya erteler. Broker kapalıyken ya da bağlantıyı engellerken (`connection.blocked`) veritabanına dokunmaz; satırlar bekler. İstek hiçbir zaman broker'ı beklemez.
5. **Tekrar güvenlidir.** `message-id` ve `cloudEvents_id` Keycloak'ın olay kimliğidir, yeniden yayımda değişmez. Onaydan sonra silme kaybolursa satır aynı kimlikle bir daha gider; tüketici `(source, id)` ile eler (karar 6). Sıra garanti değildir (karar 5).
6. **Vazgeçme yok.** Yalnız broker'ın onayladığı satır silinir. Aktarıcı hiçbir satırdan vazgeçmez: onaylanmayan satır, ne kadar sürerse sürsün, en çok 5 dakikada bir yeniden denenir (core'un `core_event_outbox`'ı gibi; kalıpta aktarıcı başarıya kadar dener). Olay kaybı yerine alarm: en eski bekleyen bir saati geçince izleme uyarır. Keycloak için sapma 8 yoktur.
7. **Metrikler** bütün giden kutularının ailesindedir (core `docs/outbox-metrics.md`), `outbox="sky_event_outbox"`: `skylab_outbox_pending`, `skylab_outbox_oldest_pending_seconds`, `skylab_outbox_read_errors_total`, `skylab_outbox_last_read_timestamp_seconds`; Keycloak'ın yönetim arayüzündeki `/metrics`'te. `skylab_outbox_given_up_total` yoktur (`core_event_outbox` gibi). Eşik core'unkiyle aynı: en eski bekleyen bir saati geçerse uyarı.
8. **Eşitleme turu kalır.** Olay yine uyandırıcıdır, tüketici veriyi Keycloak'tan okur (ADR-0008). Periyodik tur, olayın göremediği değişiklikler (IdP eşleyicisinin girişte verdiği üyelik, grup silinince üyeler) için güvenlik ağıdır; kayıp olayı kapatmak için değil.

**Sonuçlar:**
- Sapma 4 kapanır. Ek 2026-10-26'daki "Sapma 4'ün devamı", olay kataloğu ekindeki "giden kutusuz ve confirms'süz yayın sürer" ve `core.events` ekindeki "Sapma 4 sürer" maddeleri bu tarihten önceki hâli anlatır.
- e-skylab-keycloak: sağlayıcı 3.6.0 (giden kutusu, aktarıcı, metrikler, Liquibase değişiklik seti); `asyncapi.json`'da açıklama, işlemlerin AMQP bağında `mandatory: true` ve TLS sunucu tanımı (`amqps`, 5671; sağlayıcı 3.5.0'dan beri TLS'le bağlanır). Mesaj şemaları ve örnekler değişmez; tüketicilerin sözleşmesi aynı kalır. Belgenin özeti değiştiği için core'un kopyası (`contracts/keycloak.asyncapi.json`, `contracts/producers.json`) ve `docs/events/contracts.json`'daki sabit aynı gün güncellenir.
- ops: izleme Keycloak'ın giden kutusu ailesini de okur (`bekleyen`, bayat göstergeler).
- Yayın: tablo ilk açılışta kurulur; 3.5.0'a dönüşte tablo yerinde kalır, dokunulmaz, bekleyen satırlar ileri yayında aynı kimlikle gider.

**Endüstri uygulamasıyla karşılaştırma (bu ek).**
- **Uyanlar:**
  - Transactional outbox ve polling publisher (microservices.io): olay iş kaydıyla aynı işlemde, aktarıcı ayrı; idempotent consumer.
  - RabbitMQ güvenilirlik rehberi: publisher confirms, kalıcı mesaj, `mandatory` ve alternate exchange; onaylar beklenirken yayımlar art arda gider (rehberin "toplu yayım, onayları sonra işle" yolu).
  - `FOR UPDATE SKIP LOCKED` ile birden çok aktarıcı: Postgres iş kuyruklarının kalıbı (karar 9'daki River, Oban, GoodJob).
  - Vazgeçmeyen aktarıcı: kalıpta aktarıcı başarıya kadar dener (core'un aktarıcısı gibi); uzun bekleme sessiz kalmaz, en eski bekleyenin yaşı alarm verir.
  - Açık kaynak Keycloak eklentileri (fork'umuzun kaynağı RabbitMQ dinleyicisi, Kafka dinleyicisi, webhook yayıcısı) giden kutusu kullanmaz: commit sonrası doğrudan yayın ya da bellekte yeniden deneme, en çok bir kez. Bu ek onların değil, genel güvenilir mesajlaşma kalıbının ve core'un aktarıcısının kurallarını izler.
- **Sapmalar:**
  - Keycloak'ın `JpaEntityProvider` SPI'ı belgelidir ama Keycloak onu desteklenmeyen API sayar (uyarısız değişebilir). Varlık sınıfı kullanılmaz, satırlar işlemin JDBC bağlantısında düz SQL'le yazılır; her Keycloak yükseltmesinde entegrasyon testi sağlayıcıyı gerçek veritabanında açar.
  - Sapma 1, 6, 7, 8, 9, 11, 12, 13 bu ekin konusu değildir.

**Kaynaklar:**
- microservices.io, Transactional outbox: https://microservices.io/patterns/data/transactional-outbox.html
- microservices.io, Polling publisher: https://microservices.io/patterns/data/polling-publisher.html
- RabbitMQ, Consumer Acknowledgements and Publisher Confirms: https://www.rabbitmq.com/docs/confirms
- RabbitMQ, Reliability Guide: https://www.rabbitmq.com/docs/reliability
- RabbitMQ, Publishers (unroutable messages, mandatory): https://www.rabbitmq.com/docs/publishers
- Keycloak Server Developer Guide, JPA entity providers: https://www.keycloak.org/docs/latest/server_development/#_extensions_jpa
- PostgreSQL, SELECT … FOR UPDATE SKIP LOCKED: https://www.postgresql.org/docs/current/sql-select.html#SQL-FOR-UPDATE-SHARE

## Ek (2026-12-07): Hesap silme broker'dan gider; rıza yazımı ve kitle okuma eşzamanlıdır ve bu istisna değildir

Karar (Yusuf, 2026-12-07; sektör uyum denetimi M8 ve M9; RabbitMQ sektörle tam uyumlu kullanılır, istisna da sapmadır). Karar 1–16 ve önceki ekler, aşağıda değişenler dışında aynen geçerlidir.

1. **Karar 2 değişir: Erasure command HTTP değildir.** core silme zamanı gelince `core.account.erasure_requested` olayını `core_event_outbox`'tan `core.events`'e yayımlar. Olay yalnız `request_id` ve `sub` taşır; adresi gereken servis adresleri core'dan claim check'le okur. Her servis kendi verisini siler ve kendi exchange'inde `<servis>.account.erasure_completed` ile bildirir; core cevapları toplar ve sagayı sürdürür. Ayrıntı, topoloji ve geçiş ADR-0106'dadır.
2. **Sapma 9 daralır.** Silme komutu için kapanır. Karar 2'nin listesinde kalan posta ve bildirim gönderimi (`Idempotency-Key`'li HTTP, çağıranın giden kutusundan) ile Forms'ta Okuyucu kaldırma için sürer; bu ekin konusu değildir, karar bekler.
3. **Karar 13 ve 14 istisna değil, bu iki iş için sektörün önerdiği yoldur.** Metinleri aynen geçerlidir; yalnız "istisna" adı kalkar, gerekçe şudur:
   - **Rıza yazımı (karar 13).** Rızanın tek kaydı core'dadır. Ürün kişiye "onayın kaydedildi" demeden ve o rızaya dayanarak bir şey göndermeden önce kaydın yazıldığını bilmelidir; yani çağıran cevabı bekler. Microsoft'un mikroservis iletişim rehberi bu durumda eşzamanlı API'yi seçer: çağıran, aşağı akıştaki servisin cevabına ihtiyaç duyduğu için eşzamanlı çağırır. Rızayı bir kişi bekler: ürün ona sonucu o an söyler. Kişinin beklemediği komutun broker'dan gitmesi (ADR-0104) ile kişinin beklediği yazımın eşzamanlı olması aynı çizgidir; olayla yazılsaydı ürün kaydın yazıldığını bilmeden "kaydedildi" derdi. Rızadan doğan olayları gerekirse kaydın sahibi core yayımlar.
   - **Kitle okuma (karar 14).** Gönderim kararı o anki üyeliğe, tercihe ve rızaya göre verilmelidir. Azure'un Materialized View deseni, olayla beslenen kopyanın kaynağın tam tutarlı kopyası olmayabileceğini ve tutarlılık öncelikliyse desenin uygun olmayabileceğini yazar; geç kalan bir olayla kopya, rızasını geri almış kişiye posta gönderebilirdi. Kitleyi gönderim anında kaynaktan okumak Microsoft Customer Insights Journeys'in de yoludur (karşılaştırma bölümü).
   - Karar 3'teki cümle buna göre "core'un sahip olduğu iki ortak kayda alan servisleri eşzamanlı çağrıyla gelir" olarak düzeltildi.
4. **Sapma 12 kapanır.** Saf olay mimarisinde iki iş de olayla yapılırdı; ama sektör bu iki iş için olayı ve kopyayı değil, eşzamanlı çağrıyı önerir (madde 3). Kuyruksuz eşzamanlı çağrının bedeli (core kapalıyken rıza yazılamaz, gönderim bekler) bilinçlidir: iki durumda da yanlış bir kayıt ya da yanlış bir posta yerine bekleme seçilir.

**Sonuçlar:**
- ADR-0106 yeni karardır; ADR-0051 karar 1–2 ve ADR-0053'ün tekrar yolu ona göre değişir.
- Karar 2, karar 3'teki cümle, karar 13 ve 14'ün başlıkları, sapma 9 ve 12, Consequences'ın ADR-0051 maddesi ve core.events ekinin madde 1, 2, 4 ve SkyNotify kuyruğu maddesi yerinde işaretlendi; ADR-0104 karar 2 ve ADR-0075'in "iki istisna" cümlesi de.
- CONTEXT: Erasure command ve Integration event tanımları düzeltildi.

**Endüstri uygulamasıyla karşılaştırma (bu ek).**
- **Uyanlar:** sonucunu bekleyen istek için eşzamanlı API, tutarlılığın öncelikli olduğu sorguda kaynaktan okuma (Microsoft mikroservis iletişim rehberi, Azure Materialized View); silme için ADR-0106'nın uyanları (Saga, transactional outbox, idempotent consumer, competing consumers, claim check).
- **Sapmalar:** sapma 9'un kalan kısmı (posta, bildirim gönderimi, Okuyucu kaldırma) bu ekin konusu değildir.

**Kaynaklar:**
- Microsoft Learn, Interservice communication in microservices (synchronous versus asynchronous messaging): https://learn.microsoft.com/en-us/azure/architecture/microservices/design/interservice-communication
- Microsoft Learn, Materialized View pattern: https://learn.microsoft.com/en-us/azure/architecture/patterns/materialized-view

## Ek (2026-12-22): Keycloak giriş bilgisi değişikliklerini yayımlar; amaç kişiye haber vermektir

Önceki kararlar ve ekler, aşağıda değişenler dışında aynen geçerlidir.

1. **Kataloğa iki kullanıcı olayı girer: `UPDATE_CREDENTIAL` ve `REMOVE_CREDENTIAL`.** Kişi parolasını koyunca ya da değiştirince, doğrulama uygulaması ya da geçiş anahtarı ekleyince ya da kaldırınca Keycloak bir olay yayımlar (sağlayıcı 3.7.0). Türler `com.yildizskylab.keycloak.update_credential` ve `com.yildizskylab.keycloak.remove_credential`'dır.
2. **Gövdeye tek alan eklenir: `credentialType`.** Değeri `password`, `otp`, `webauthn-passwordless`, `webauthn` ya da `other`'dır. Listede olmayan tür `other` olur, ham değeri yazılmaz. Anahtarın kimliği, etiketi ve cihaz adı, kişinin adı, e-postası ve IP adresi olayda yoktur.
3. **Bir değişiklik bir olaydır.** Keycloak'ın aynı değişiklik için ürettiği eskimiş eşler (`UPDATE_PASSWORD`, `UPDATE_TOTP`, `REMOVE_TOTP`) ve başarısız denemeler yayımlanmaz.
4. **Bu olaylar eşitleme uyandırıcısı değildir.** Öbür Keycloak olayları core'a "yeniden oku" der ve kaçanı periyodik tur yakalar. Giriş bilgisi değişikliğini yakalayan bir tur yoktur; teslimin güvencesi giden kutusu, publisher confirms, gecikmeli yeniden deneme ve DLQ'dur. Aynı olay iki kez gelebilir, haber veren tüketici olay kimliğiyle eler.
5. **Haberi core verir.** Kime, hangi kanaldan ne söyleneceği core'un işidir; Keycloak posta atmaz. İlk parola ile parola değişikliği olayda ayrılmaz, yeni hesabı ayıklamak da core'dadır. core bu türleri henüz işlemez: mesajı alır, onaylar ve yok sayar.
6. **Şema sürümü `:1` kalır.** Tür ve alan eklemek eski tüketiciyi kırmaz. Önce `core.keycloak`'a iki bağ kurulur, sonra sağlayıcı yayına çıkar; ters sırada olaylar `unrouted`'a düşer ve alarm çalar.

**Sonuçlar:**
- Yöneticinin konsoldan ya da Admin API'siyle koyduğu parola ve sildiği giriş bilgisi olay üretmez: Keycloak bunları kullanıcı olayı değil, katalogda olmayan bir yönetici olayı olarak yazar.
- Microsoft hesabıyla giren kişinin parolası Keycloak'ta olmadığından, o parolanın değişmesi de olay üretmez.
- Olay dizini, sözleşme sabiti ve quickstart topolojisi bu ekle güncellendi.

**Endüstri uygulamasıyla karşılaştırma (bu ek).**
- **Uyanlar:** Doğrulama yöntemi eklenince ya da değişince kişiye ayrıca haber verilmesini OWASP ve NIST ister; bu olaylar onun kaynağıdır. Eskimiş türler yerine Keycloak'ın önerdiği iki tür kullanılır. Olay veri değil, kimlik ve sınıf taşır.
- **Sapmalar:** Keycloak konsolundan ya da yönetim API'siyle yapılan değişiklik bu olaylarla kişiye haber verilemez, çünkü olayı yayımlanmaz.

**Kaynaklar:**
- OWASP, Multifactor Authentication Cheat Sheet: https://cheatsheetseries.owasp.org/cheatsheets/Multifactor_Authentication_Cheat_Sheet.html
- NIST SP 800-63B-4, Account Notifications: https://pages.nist.gov/800-63-4/sp800-63b.html
- Keycloak, `EventType` (eskimiş ve yeni türler): https://github.com/keycloak/keycloak/blob/26.8.3/server-spi-private/src/main/java/org/keycloak/events/EventType.java

## Ek (2026-12-25): Keycloak giriş hesabı bağlama ve kaldırmayı yayımlar

Önceki kararlar ve ekler aynen geçerlidir; bu ek "giriş bilgisi değişiklikleri" ekinin kalıbını iki olaya daha uygular.

1. **Kataloğa iki kullanıcı olayı girer: `FEDERATED_IDENTITY_LINK` ve `REMOVE_FEDERATED_IDENTITY`** (sağlayıcı 3.8.0). İlki var olan hesaba kimlik sağlayıcının (YTÜ Microsoft) bir giriş hesabı bağlanınca, ikincisi kişi bağı kaldırınca çıkar.
2. **Gövde yalnız kimliklerdir.** Sağlayıcının adı ve bağlanan hesabın kullanıcı adı (okul adresi) olayda yoktur.
3. **Yeni hesap ayrı olaydır.** Hesabı açan ilk giriş yalnız `REGISTER` üretir, bağlı hesapla yeniden giriş bu olayları üretmez. Kayıttan hemen sonraki bağlamayı ayıklamak core'dadır.
4. **Haberi core verir**, hesap güvenliği bildirimlerinin ayarıyla. Aynı olay iki kez gelirse kimliğiyle elenir. Kaçanı yakalayan bir tur yoktur.
5. **Şema sürümü `:1` kalır.** Önce şablonun yeni başlıkları ve core, sonra `core.keycloak`'a iki bağ, en son sağlayıcı yayına çıkar.

**Endüstri uygulamasıyla karşılaştırma (bu ek).**
- **Uyanlar:** NIST SP 800-63C-4, var olan hesaba yeni bir federe kimlik eklenince ve hesap kapanmadan kaldırılınca kişiye haber verilmesini şart koşar. Olay veri değil, kimlik taşır.
- **Sapmalar:** yeni sapma yok; önceki ekin sapması bu olaylar için de geçerlidir.

**Kaynaklar:**
- NIST SP 800-63C-4, RP Subscriber Accounts (federe kimlik eklenmesi ve kaldırılması bildirimi): https://pages.nist.gov/800-63-4/sp800-63c.html
- Keycloak, `EventType`: https://github.com/keycloak/keycloak/blob/26.8.3/server-spi-private/src/main/java/org/keycloak/events/EventType.java
