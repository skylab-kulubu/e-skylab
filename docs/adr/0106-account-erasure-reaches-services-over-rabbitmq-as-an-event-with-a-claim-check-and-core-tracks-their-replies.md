---
status: accepted
---

# Hesap silme servislere RabbitMQ'dan gider: core silme olayını giden kutusundan yayımlar, olay adres taşımaz, adresi gereken servis core'dan okur (claim check); her servis kendi verisini silip bittiğini kendi olayıyla bildirir, core cevapları saga olarak izler

_Güncelleme (2026-12-12) — SkyNotify için eşleşen yedek çifti olmadan silme tekrarı başlatılmaz. Boş adres listesinin hangi durumlarda kullanılabileceği sondaki ekte açıklanıyor._

ADR-0051 hesap silmeyi core'un silme işçisine verdi: işçi her servise bir Erasure command gönderir, her servisin onayını bekler, kimliği en son siler. Komut bugün HTTP'dir: core `core-erasure` istemcisinin servise özel token'ıyla her servise `PUT …/account-erasures/{request_id}` atar; gövdede kişinin `sub`'ı ve en çok üç adresi vardır. ADR-0071 karar 2 komutları HTTP'de bıraktı, sapma 9 bunu yazdı.

Bugünkü durum (2026-12-07):
- Hedefler: SkyNotify (`/v1`, uygulama izni), Forms (`/internal`), CMS (inscribed; ucu yok, operatör elle yapar ve `erasure-manual-step` ile kaydeder). SkyMail hedefi core-backend #532 ile HTTP olarak ekleniyor (Keycloak'ta `account-erase-skymail` kapsamı ve `skymail:account:erase` rolüyle).
- Her servis için ayrı Keycloak kapsamı ve silme rolü (`account-erase-<servis>`, `<servis>:account:erase`), core'da servis başına token önbelleği, gece dönen istemci sırrı.
- Yeniden deneme core'un işçisinde: geçici hatada 48 saate kadar ertelenir, sonra 8 deneme, sonra elle müdahale. Durum `account_deletion_requests` ve `account_deletion_steps`'tedir.
- Broker production'da çalışıyor (ADR-0071). core `core.events`'e giden kutusundan yayımlıyor; `core.account.erasure_started` SkyNotify'ın ve SkyMail'in kuyruklarına (`skynotify.core`, `skymail.core`, ikisi de `core.account.*`'a bağlı) gidiyor ve kişiyi orada engelliyor. ADR-0104 bir komutu adres taşımadan (claim check) RabbitMQ'dan göndermenin kalıbını kurdu.

Sektör uyum denetimi (2026-12, M8) komutların broker'dan geçmemesini sapma saydı. Karar (Yusuf, 2026-12-07; RabbitMQ sektörle tam uyumlu kullanılır, istisna da sapmadır): hesap silme RabbitMQ'ya taşınır; rıza yazımı ve kitle okuma eşzamanlı kalır ve ADR-0071'e gerekçesi yazılır (ADR-0071'in 2026-12-07 eki).

## Karar

1. **Silme olayı: `core.account.erasure_requested`.**
   - core, isteği servis adımlarına getirdiğinde (kimlik kapatıldı, oturumlar kapandı, core'un kendi adımları bitti; aşağıda "yayım koşulu") olayı isteğin durumuyla aynı veritabanı işleminde `core_event_outbox`'a yazar. Yayın `core.events`'e (topic) mevcut aktarıcıyla gider: publisher confirms, `mandatory`, onaylanmayan satır vazgeçilmeden yeniden denenir (ADR-0071'in core.events eki, madde 7).
   - Zarf ADR-0071'in katalog ekindeki kuraldır: CloudEvents 1.0 yapılı JSON, `source` `https://api.yildizskylab.com`, `type` `com.yildizskylab.core.account.erasure_requested`, routing key `core.account.erasure_requested`, `id` giden kutusu satırının kimliği, `dataschema` `tag:yildizskylab.com,2026:schema:core.account.erasure_requested:1`.
   - `data` yalnız `{"request_id": "<silme isteği>", "sub": "<Keycloak sub>"}`'dır. Adres, ad ve başka alan yoktur. `version` yoktur (ADR-0071'in core.events eki madde 4'ten sapma; bkz. sapmalar): istek geri alınmaz, sıra önemsizdir; aynı isteğin her yayımı aynı işi ister.
   - Her yayım yeni bir giden kutusu satırıdır (yeni `id`). Aynı istek yeniden yayımlanırsa (elle yeniden deneme; madde 6) servisler işi `request_id` ile tekrar güvenli yapar.
   - **İlk yayım HTTP sonucundan bağımsızdır:** yolu `event` ya da `both` olan servis varsa ve yayım kaydı yoksa olay yazılır, `both` servisleri HTTP'den onaylanmış olsa da (yoksa `both` hiçbir şeyi sınamaz). "Cevap bekliyor" ertelemesi yalnız onaysız `event`/`both` servisi kaldıysa yazılır. Yayım kaydı hedeflediği servisleri tutar; bir servisin yolu sonradan `event`/`both` olur, o servis hedeflenmemişse ve adımı onaylanmamışsa işçi açık istek için olayı yeniden yayımlar (örneğin Forms `http`'den `event`'e geçerken).
   - Olay `core.account.erasure_started`'ın yerini almaz: o, istek yazılınca gider ve kişiyi engeller; bu, silme zamanı gelince gider ve veriyi sildirir.
   - **Yayım koşulu.** Bugünkü servis adımlarının koşulları aynen geçerlidir: platform engeli kaydedildi, `disable_identity` ve `logout_sessions` tamam, core'un kendi silme adımları (rıza, SkyPass, tercihler) tamam; yolu `event` ya da `both` olan servislerin en uzun "kimlik kapandıktan sonra bekleme" süresi doldu (bugün bu servislerin hepsinin erişim kapısı var, bekleme 0; CMS'in 6 dakikası `manual` yoluna uygulanır); kişinin adresleri okunabiliyor ve en çok üç tane. Adres okunamazsa olay yazılmaz, `erasure_addresses_failed` bugünkü gibi işler.

2. **Olay adres taşımaz; adresi gereken servis core'dan okur (claim check).**
   - core'da yeni uç `GET /v1/account-erasures/{request_id}`, uygulama izniyle (ADR-0101): `core` istemcisinin `account-erasures:read` rolü, yalnız adresle veri tutan servislerin servis hesaplarına doğrudan verilir (SkyNotify `skynotify-backend`, Forms `forms`). Kişinin token'ı rolü taşısa da reddedilir. Uç API belgesinde "Uygulama izni" olarak durur.
   - Cevap bugünkü komut gövdesidir: `{"request_id", "subject_id", "emails": [0–3 adres]}`. Adresler her çağrıda bugünkü kaynaklardan taze okunur (Keycloak'taki kapalı kullanıcı ve core'un `users` satırı); core onları hiçbir yere yazmaz.
   - Yalnız canlı istek cevaplanır: olay yayımlanmış, istek bitmemiş ve **çağıran servisin adımı henüz onaylanmamış**. core çağıranı token'ın `azp`'sinden kayıt defterindeki servise eşler. Servisi onaylanmış ya da bitmiş istek ve yolu `http` olan servis `410 erasure_not_live`, bilinmeyen istek `404`, izinsiz çağıran `403`, Keycloak okunamıyorsa `503 erasure_addresses_unavailable` (`Retry-After`) döner.
   - Adres kullanmayan servisler uca hiç gelmez: SkyMail kişiyi `sub`'la siler ve silme sürdüğünü core'un üye okuma ucundan (`POST /v1/members/resolve`) zaten doğrular; CMS yalnız `sub`'ı değiştirir.
   - Böylece kuyrukta, DLQ'da, bekleme kuyruklarında ve günlükte adres yoktur (ADR-0071 karar 5); kopyalarda yalnız `request_id` ve `sub` kalır.

3. **Topoloji (ops kurar; ADR-0071 karar 4 ve 7, sapma 7).**
   - **Servislerin kuyrukları.** `skynotify.core` ve `skymail.core` zaten `core.account.*`'a bağlıdır; yeni bağ gerekmez. Forms için `forms.core` (quorum, DLQ `forms.core.dlq`, yeniden deneme exchange'i `forms.retry`, bekleme kuyrukları `forms.core.retry.10s|1m|10m|1h`) yalnız `core.account.erasure_requested`'a bağlanır; bağ Forms'un tüketicisi yayına çıkarken kurulur, öncesinde tüketicisiz kuyrukta olay birikmez. inscribed bir tüketici yazınca aynı kalıpla kendi kuyruğunu alır.
   - **Cevap exchange'leri.** Her servis cevabını kendi exchange'ine kendi önekiyle yazar (karar 7): `skynotify.events` (yeni, topic; `events` policy'siyle alternate exchange `unrouted`), `skymail.events` (var), `forms.events` (var).
   - **core'un cevap kuyruğu.** `core.erasure` (quorum, DLQ, `core.retry` üzerinden bekleme kuyrukları) `skynotify.account.erasure_completed`, `skymail.account.erasure_completed` ve `forms.account.erasure_completed`'e bağlanır. Kuyruk yayıncıya göre değil amaca göre adlanır: üç yayıncının aynı cevabını tek işleyici okur.
   - **Kullanıcılar.** core yalnız `core.erasure`'ı da okur (`^core\.(forms|keycloak|erasure)$`). SkyNotify `skynotify.events`'e yalnız `skynotify.account.erasure_completed` yazar. SkyMail `skymail.events`'e yalnız `skymail.account.erasure_completed` yazar (Exchange işçisinin `skymail.alias.*` izni ayrı kalır). Forms'un `forms.events` izni (`^forms\.`) yeterlidir; okuma `forms.core`, yazma `forms.retry` eklenir. Hiçbirinde configure yoktur. `consumers` ve `retries` policy desenleri `forms`'u kapsar.
   - Kaynak dosyalar ops'un `topology.json` ve `users.json`'udur; RabbitMQ topoloji sihirbazı eksik nesneyi ekler, değişmezi değiştirmez.

4. **Tüketici kuralları (her servis).**
   - Elle ack, sınırlı prefetch; olay `(source, id)` ile `consumed_events`'e yan etkiyle aynı işlemde yazılır (ADR-0071 karar 6; Go servislerinde skykit-go `events`).
   - Önce kişi engellenir (erişim kapısı; `erasure_started` kaçmışsa da; servis bugünkü HTTP ucunda silmenin gerçekten sürdüğünü core'a soruyorsa aynı denetimi engelden önce yapar), sonra silinir. İş `request_id` ile tekrar güvenlidir: makbuz tablosu olan servis (SkyNotify, SkyMail) önce makbuzuna bakar ve varsa claim check'e gitmeden makbuzdan cevap verir (iş HTTP'den ya da önceki teslimden yapılmış olabilir); olmayan (Forms, CMS) işi yeniden yapar ve `0` sayar.
   - Cevap, silmenin (ya da makbuzun) işlemiyle aynı işlemde servisin giden kutusuna yazılır ve publisher confirms ile yayımlanır (transactional outbox). Cevap kimliği belirlenimlidir: UUIDv5(servis başına sabit ad alanı, `request_id` + `/` + tetikleyen olayın `id`'si). Aynı teslimin tekrarı aynı kimliği üretir ve core `(source, id)` ile eler; aynı isteğin yeniden yayımı yeni kimlik üretir ve işlenir (correlation identifier `request_id`'dir).
   - Geçici hata (veritabanı, Keycloak'a bağlı claim check `503`'ü ya da `429`'u, Graph gibi dış servis, bitmemiş iş) süreç içinde kısa aralıkla, sonra bekleme kuyruklarıyla (10 sn, 1, 10, 60 dk) yeniden denenir, sonra DLQ'ya düşer (ADR-0071'in gecikmeli yeniden deneme eki). Bugünkü `202` (iş sürüyor) de geçici hatadır: servis yaptığını işler, kalanı bekleme kuyruğundan döner.
   - Kalıcı hata (okunamayan zarf, tanınmayan şema sürümü, verisinde kişi ya da istek yok, claim check `404`) cevapsız DLQ'ya gider. Claim check `410` işin bittiğini ya da artık canlı olmadığını söyler: hiçbir şey yapılmaz, cevapsız ack'lenir.
   - Bir servisin birden çok örneği aynı kuyrukta yarışır (competing consumers); tekrar güvenli iş ve makbuz bunu taşır.
   - Kayıt kuralları aynen geçerlidir: gövde ve adresler günlüğe, metriğe, hata metnine yazılmaz.

5. **Cevap ve core'daki saga durumu.**
   - Cevap türü `com.yildizskylab.<servis>.account.erasure_completed` (routing key `<servis>.account.erasure_completed`), `source` servisin sabit URI'si (`https://notify.yildizskylab.com`, `https://mail.yildizskylab.com`, `https://forms.yildizskylab.com`), şema sürümü 1. `data`: `{"request_id", "completed_at", "counts": {…}}`; `counts` bugünkü makbuzun sayılarıdır (snake_case, negatif olmayan tam sayı, en çok 32 anahtar, kişisel veri yok).
   - core `core.erasure`'dan okur. Cevabın `source`'u kayıt defterindeki servisin kaynağı ve routing key'i o servisin önekiyle uyuşmalı; uymayan cevap DLQ'ya gider. Adımın onayı (sayılarıyla) ve `(source, id)` kaydı tek işlemdedir; onay yoksa yazılır (`ON CONFLICT DO NOTHING`; ilk onay korunur), varsa (adımı HTTP onaylamışsa ya da istek bitmişse) cevabın geldiği an adımın satırına yazılır ve sayıları, önceki onay `http` ise, onaylanmış sayılarla karşılaştırılır (makbuzsuz servisin tekrarı `0` sayar, karşılaştırılmaz), fark ölçüye düşer. Ardından istek hemen sıraya alınır (`next_attempt_at` şimdi). Tüketicinin yazımı işçinin kira çitinin dışındadır; bu yüzden işçi ertelemeyi yazarken yayımdan sonra gelmiş bir onay görürse isteği bir saat sonraya değil hemen sıraya alır.
   - İşçi olayı geçişin son işleminde yazar ve isteği aynı işlemde "cevap bekliyor" diye erteler (`erase_<servis>_awaiting_reply`); bu erteleme bugünkü 48 saatlik erteleme ufkuna bağlı değildir, deneme hakkı her zaman geri verilir, sınırı son yayımdan sayılan `ACCOUNT_ERASURE_REPLY_TIMEOUT`'tur; yayım zamanı ve olay kimliği isteğin kaydında durur. Bütün kayıt defteri servisleri onaylanınca saga bugünkü sırayla sürer: `anonymize_core`, `erase_profile_media`, `erase_staged_uploads`, `delete_identity`. Onay satırı nasıl onaylandığını (`event`, `http`, `operator`) yazar; tamamlanma kanıtı bugünkü gibi adres ve ad taşımaz.
   - "Alındı" bildirimi bugünkü gibi `erase_skynotify` onaylandıktan sonraki ilk geçişte gider.

6. **Zaman aşımı ve elle müdahale.**
   - Cevap, yayımdan sonra `ACCOUNT_ERASURE_REPLY_TIMEOUT` (varsayılan 48 saat, bugünkü erteleme ufku) içinde gelmezse istek `manual_intervention`'a gider: `erase_<servis>_reply_timeout` (kayıt defteri sırasındaki ilk eksik servis). Servis tarafındaki DLQ alarmı (DLQ > 0) bundan çok önce, ilk hatadan yaklaşık bir saat on bir dakika sonra çalar; zaman aşımı sagadaki güvenlik ağıdır.
   - Operatör servisin (ya da core'un cevap kuyruğunun) DLQ'suna ve tüketicisine bakar, nedeni giderir, sonra ya mesajı DLQ'dan geri alır ya da yeni operatör komutu `erasure-redispatch --request <id>`'yi çalıştırır (olay servise hiç ulaşmadıysa DLQ'da mesaj yoktur; bugün operatörün yeniden deneme yolu yok, kişinin yeniden denemesi makbuzla çalışır). Geri alınan cevap, isteğin son hata kodu o servisin `erase_<servis>_reply_timeout`'u iken adımı onaylarsa core isteği `pending`'e döndürür (`erasure-manual-step`'teki gibi), saga kendiliğinden sürer. `erasure-redispatch` yalnız `_reply_timeout`'taki isteği kabul eder, isteğe kalıcı bir "yeniden yayımla" işareti koyar ve `pending`'e döndürür; kişinin yeniden denemesi de, son hata kodu `erase_<servis>_reply_timeout` ise, kodu silmeden önce aynı işareti yazar. İşaret yayımla aynı işlemde silinir (tek seferlik). İşçi olayı yeni kimlikle yalnız bu işaret varken ya da madde 1'deki hedeflenmemiş servis için yeniden yayımlar; `erasure-manual-step`'in `pending`'e dönüşü yayım yapmaz; işi bitmiş servis makbuzundan aynı cevabı verir ya da claim check'ten `410` alır.
   - **Tüketicisi olmayan servis** (bugün CMS): kayıt defterindeki yolu `manual`'dır. Bekleme süresi dolunca adım hemen `manual_intervention`'a gider (`erase_<servis>_manual`); operatör işi elle yapar ve `erasure-manual-step` ile kaydeder (onay `operator_recorded: 1`, ADR-0051'in 2026-10-27 eki). Komut `_manual`'ı ve geçiş sürerken `_rejected_404`'ü kabul eder; başka hiçbir hatayı kaydetmez.
   - 20. gün bekçisi, açık, gecikmiş ve elle müdahale sayaçları ve alarm aynen kalır. Yeni ölçü: cevap bekleyen istek sayısı.

7. **Geri yükleme sonrası tekrar (ADR-0053).** ADR-0053'ün kararı aynen geçerlidir: yeni kayıt tutulmaz, adresler eşleşen core ve Keycloak dökümlerinden yalnız belleğe okunur. `replay-from-backup` geri yüklenen servisin yoluna göre çalışır:
   - **`http` ve `both`:** bugünkü HTTP komutu.
   - **`event`:** komut bitmiş istekleri, gerekiyorsa adresleriyle, satır satır standart çıktıya yazar (`request_id`, `subject_id`, adres gereken serviste `emails`). Operatör bunu geri yüklenen servisin kendi tekrar komutuna boruyla verir (`docker exec -i`); servis olay işleyicisinin kullandığı aynı silme işini yapar, makbuzunu yazar ve sayıları basar. Adresler yalnız boruda ve iki sürecin belleğindedir; core'a, kuyruğa ya da servise yazılmaz (makbuz adres taşımaz). Olay yeniden yayımlanmaz: bitmiş istek için öbür servislere iş yoktur.
   - **`manual`:** bugünkü gibi elle (ADR-0051'in 2026-10-27 eki).
   - Tekrar komutu core'un veritabanına yazmaz (bugünkü gibi salt okur); sonuç ve sayılar kişisel veri olmadan kaydedilir.

8. **Geçiş: kısa çift yol, sonra HTTP kalkar.**
   - core'un kayıt defterinde her servisin yolu tek ayardadır: `ACCOUNT_ERASURE_TRANSPORTS` (`skynotify=…,skymail=…,forms=…,cms=…`), değerler `http`, `both`, `event`, `manual`. Değişken yoksa her servis `http`'dir (bugünkü davranış; yeni imaj ayar girilmeden de açılır). Değişken varsa her servis tam bir kez yazılır, eksik ya da bilinmeyen değer açılışı durdurur (yalnız değişkenin adı söylenir). Servis URL'si yalnız `http` ve `both` için gerekir.
   - `both`'ta core olayı yayımlar ve HTTP komutunu da gönderir; adım hangisi önce onaylarsa onunla onaylanır. İki yol aynı işi `request_id` ile yapar: makbuz ve istek kilidi işi bir kez yaptırır. HTTP eşzamanlı olduğu için adımı çoğu zaman o onaylar; bu yüzden sonra gelen cevap da adımın satırına yazılır (cevabın geldiği an) ve sayıları HTTP sonucununkiyle karşılaştırılır, fark ölçüye düşer. `both` cevap hattını (tüketici, giden kutusu, cevap kuyruğu, core'un tüketicisi) adımı onaylatmadan sınar; makbuzlu servis çoğu zaman makbuzdan cevap verdiği için claim check'i ve olayla silmeyi ancak `event`'teki deneme silmesi sınar.
   - Sıra: (0) SkyMail önce bugünkü HTTP yoluyla silme zincirine girer (core-backend #532; Keycloak'ta kapsam ve rol, core'da URL): verisi silinmeyen servis taşıma yolunu beklemez; (1) ops topolojisi ve kullanıcıları; (2) SkyNotify ve SkyMail tüketicileri ve cevap yayıncıları (core olayı yayımlamadıkça zararsız); (3) Keycloak'ta `account-erasures:read`; (4) core: SkyNotify `both`, SkyMail `both`, Forms `http`, CMS `manual`; (5) her ortamda bir deneme hesabının silinmesi: kanıtta SkyNotify'ın ve SkyMail'in cevabı gelmiş (`reply_received_at` dolu ya da onay `event`) ve sayıları HTTP sonucuyla aynıdır; (6) aynı gün SkyNotify ve SkyMail `event` ve ikinci deneme silmesi: onaylar `event`; (7) HTTP'nin kaldırılması: core'un HTTP göndericisi, token önbelleği ve URL ayarları; SkyNotify'ın ve SkyMail'in `PUT` uçları ve silme token doğrulayıcıları; Keycloak'ta `account-erase-skynotify`, `account-erase-skymail`, `account-erase-cms` kapsamları ve rolleri; Forms da olay yoluna geçince `core-erasure` istemcisi, `account-erase-forms` ve rotator'daki `core-erasure` sırrı.
   - Gün sayılan bir uyumluluk penceresi yoktur: silme eşzamansızdır, bir hata isteği bekletir ama veri kaybettirmez; `both` yalnız core yayını ile o ortamdaki deneme silmesi arasında açıktır.
   - SkyMail'in HTTP hedefi (core-backend #532) kalıcı değildir; SkyNotify'la aynı adımlarla olay yoluna geçer ve 7. adımda kalkar.
   - Forms (Fatih'in) tüketicisini yazana kadar `http` kalır. Makbuzu olmadığı için `both`'ta HTTP adımı onaylayınca claim check `410` döner ve cevap gelmez, paralel koşu bir şey kanıtlamaz; Forms bu yüzden `http`'den doğrudan `event`'e geçer, önce sandbox'ta deneme silmesiyle, geri dönüşü `http`'dir; `forms.core` bağı `forms=event`'ten önce kurulur, açık istekler için işçi olayı Forms'a yeniden yayımlar (madde 1); Forms'un `PUT` ucunu kaldırmak Fatih'in kararıdır. CMS, inscribed'a tüketici yazılana kadar `manual` kalır.

9. **Güvenlik.**
   - Silme olayını yalnız core yayımlayabilir: `core.events`'e yalnız core'un kullanıcısı ve yalnız `core.` önekli anahtarla yazar (karar 7). Cevabı yalnız servisin kendi kullanıcısı, kendi exchange'ine, kendi önekiyle yazar.
   - Adresler yalnız canlı istek için, yalnız onları kullanan servise ve yalnız o servisin adımı bitene kadar verilir.
   - Servise özel silme token'ı ve rolü kalkar; servis artık core'un komutunu token'la değil broker yetkisiyle ve claim check'le tanır.

## Consequences

- **ADR-0051:** karar 1 ve 2 değişir: komut HTTP değil RabbitMQ olayıdır, adresler gövdede değil claim check'le okunur, servise özel silme rolü ve token kalkar; her servisin onayı cevap olayıdır. Sağlayıcı-tüketici sırası, kimliğin en son silinmesi, kayıt defteri ve kanıt aynen kalır. ADR-0051'e 2026-12-07 eki.
- **ADR-0053:** karar aynen geçerli (yeni kayıt yok); olay yolundaki servise tekrar HTTP yerine servisin kendi tekrar komutuna borudan gider (madde 7). `emails: []` tekrarı boruda da vardır (döküm çifti yoksa ya da servis adres kullanmıyorsa).
- **ADR-0071:** karar 2'den Erasure command çıkar, sapma 9 bu komut için kapanır; karar 13 ve 14 sektör gerekçesiyle yeniden yazılır (ADR-0071'in 2026-12-07 eki). Yeni exchange `skynotify.events`; yeni kuyruklar `core.erasure`, `forms.core` (DLQ'ları ve bekleme kuyruklarıyla); yeni yeniden deneme exchange'i `forms.retry`.
- **ADR-0101:** yeni uygulama izni `account-erasures:read` (`core` istemcisinde; `skynotify-backend` ve `forms` servis hesapları). Geçiş bitince `skynotify:account:erase`, `skymail:account:erase`, `cms:account:erase` ve kapsamları kalkar; Forms olay yoluna geçince `skyforms:account:erase` ve `core-erasure` istemcisi de kalkar.
- **ADR-0104:** karar 2'nin son maddesindeki "öbür komutlar" listesinden Erasure command çıkar (yerinde işaretlendi).
- **ADR-0062 (saklama):** yeni kayıtlar kişisel veri taşımaz: yayım kaydı ve cevap zamanı silme kanıtıyla aynı süre (3 yıl) tutulur; `consumed_events` ve kuyruk kopyaları mevcut sürelerle (30 gün, DLQ 14 gün) kalır.
- **core:** olay türü ve `asyncapi.json` (`send` ve `core.erasure` `receive`), claim check ucu, cevap tüketicisi, `erasure-redispatch` komutu, kayıt defterinde yol ayarı, yayım kaydı ve "cevap bekliyor" ertelemesi, zaman aşımı, `manual` yolu, servis yoluna göre tekrar, ölçü, yerel silme düzeneğine (erasure harness) RabbitMQ, belgeler (`account-lifecycle.md`, `account-erasure-command.md`, `core-events.md`).
- **SkyNotify, SkyMail:** `erasure_requested` işleyicisi (mevcut tüketicide), giden kutusu ve cevap yayıncısı, stdin'den tekrar komutu, `asyncapi.json` (`receive` ve `send`), sonra HTTP ucunun kaldırılması.
- **skykit-go:** ortak giden kutusu aktarıcısı gelir; SkyNotify'ın ve SkyMail'in cevap aktarıcıları onu kullanır. core'unki ve SkyMail'in `exchange_commands`'ı aynı kalıptadır, pakete taşınmaları ayrı iştir.
- **Forms ve inscribed (Fatih):** tüketici, cevap olayı, HTTP ucu kalkmadan önce stdin'den tekrar komutu; e-skylab `docs/events/forms.asyncapi.json` ve `contracts.json` güncellenir. Kod Fatih'indir.
- **Keycloak:** `account-erasures:read` rolü; geçiş sonunda `core-erasure` ve silme kapsamlarının kaldırılması.
- **ops:** topoloji ve kullanıcılar, bekçinin beklenen tüketicileri (`core.erasure` core'un tüketicisiyle, `forms.core` Forms'unkiyle birlikte), rotator'dan `core-erasure` sırrının çıkarılması.
- **CONTEXT.md:** Erasure command ve Integration event tanımları buna göre düzeltildi.

## Endüstri uygulamasıyla karşılaştırma

Karşılaştırılan: Azure Architecture Center (Saga, Asynchronous Request-Reply, Competing Consumers, Claim-Check, Publisher-Subscriber), microservices.io (Saga, Transactional outbox, Idempotent consumer), Enterprise Integration Patterns (Scatter-Gather, Correlation Identifier), RabbitMQ belgeleri.

**Uyanlar:**
- **Saga, orkestrasyonla** (Azure Saga): merkezi denetleyici adımların durumunu tutar, yorumlar ve hatayı yönetir; sagalar izlenir (bekçi, ölçüler). Telafi işlemi yoktur, çünkü geri dönüşü olmayan adım (pivot) baştadır: istek geri alınmaz, platform engeli ve kimliğin kapatılması önce gelir; sonraki her adım Azure'un tarifindeki "retryable transaction"dır: tekrar güvenli, sonunda tutarlı duruma varır. Silme sürerken kişinin her yerde engellenmesi deseninin "semantic lock" karşı önlemidir.
- **Cevap mesajı** (microservices.io orkestrasyon örneği): katılımcı işini yerel işlemle yapar ve sonucu mesajla bildirir; orkestratör cevapları toplar.
- **Scatter-Gather ve Correlation Identifier** (EIP): istek yayın kanalıyla (EIP'nin publish-subscribe'lı biçimi) birden çok alıcıya gider, cevaplar `request_id` ile eşlenir, toplayıcının tamamlanma koşulu kayıt defterindeki servislerin hepsidir.
- **Transactional outbox** (microservices.io): olay core'da isteğin durumuyla, cevap serviste silmenin işlemiyle aynı işlemde yazılır; aktarıcı publisher confirms ile yayımlar.
- **Idempotent consumer** (microservices.io): `(source, id)` kaydı yan etkiyle aynı işlemde; iş ayrıca `request_id` ile tekrar güvenli, cevap kimliği belirlenimli.
- **Competing Consumers** (Azure): servis başına bir kuyruk, servisin örnekleri yarışır; sıra garanti olmadığı için iş tekrar güvenli; zehirli mesaj DLQ'ya gider. Servisler arası dağıtım Publisher-Subscriber'dır.
- **Claim-Check** (Azure): mesaj hassas veriyi değil anahtarını taşır, alıcı veriyi sahibinden okur (ADR-0104 ile aynı).
- **Asynchronous Request-Reply** (Azure): kişiye dönük yüz bu kalıptır (Account center'ın isteği makbuz ve `202` döndürür, durum ayrı uçtan okunur). Servisler arasında desenin kendi önerisi izlenir: geri çağırma mümkünse yoklama yerine cevap itilir; burada cevap olaydır.
- RabbitMQ güvenilirlik rehberi: kalıcı mesaj, quorum kuyruk, publisher confirms, `mandatory`, elle ack, at-least-once dead-letter, gecikmeli yeniden deneme.

**Sapmalar:**
1. **Komut değil olay.** microservices.io'nun orkestrasyon örneğinde orkestratör her katılımcıya kendi kanalından komut gönderir; EIP de alıcı listeli Scatter-Gather'ın alıcıyı denetlediğini, yayın kanallısının denetimi bıraktığını yazar. Burada core tek olayı topic exchange'e yayımlar, kimin dinlediğini bilmez; tamamlanma koşulu core'un kayıt defteridir. Sonuçları: elle yeniden yayım bütün dinleyicilere gider (tekrar güvenli iş ve makbuz bunu taşır); bir servisin bağı eksikse olay ona hiç gitmez ve `unrouted`'a da düşmez (başka bağ olayı yönlendirmiştir), bunu kurulum sınaması ve saga zaman aşımı yakalar.
2. **Claim check'in deposu yayıncının kendi API'sidir,** blob deposu değil; adresler her çağrıda kaynaktan okunur (ADR-0104 sapma 3 ile aynı).
3. **Geri yükleme tekrarı broker'dan değil operatör borusundan gider** (olay yolundaki servis için). Bitmiş isteğin adresleri claim check'le verilemez (kaynakta yoktur) ve ADR-0053 yeni kayıt tutmayı reddetti; tekrar, kurtarma sırasında tek servise yapılan bir operatör işidir.
4. **Zaman aşımı otomatik yeniden yayım değil elle müdahaledir.** Yeniden yayımı operatör başlatır; kendiliğinden döngü DLQ'da kopya biriktirirdi.
5. **Forms ve CMS geçiş süresince olay yolunda değildir:** sahibi tüketiciyi yazana kadar Forms HTTP'de, CMS elle kalır.
6. **Cevap için dönüş adresi (Return Address) yok.** EIP'nin Request-Reply'ında ve microservices.io'nun orkestrasyon örneğinde cevap, isteğin gösterdiği cevap kanalına gider. Burada her servis cevabı kendi exchange'ine olay olarak yazar (ADR-0071 karar 7: yayıncı yalnız kendi exchange'ine yazar); cevabı `core.erasure`'a ops'un bağı getirir.
7. **Başarısızlık cevabı yok.** Orkestrasyonda katılımcı başarısızlığı da cevapla bildirebilir. Burada yalnız başarı cevaplanır; kalıcı hata DLQ'ya düşer, DLQ alarmı ve saga zaman aşımı yakalar (bkz. Considered Options, `erasure_failed`).
8. **Olayda `version` yok** (ADR-0071'in core.events eki madde 4 `data` = `sub` + `version` der): silme isteği geri alınmaz ve tek yönlüdür, sıralanacak sürüm yoktur; anahtar `request_id`'dir.
9. ADR-0071'in açık maddeleri aynen sürer: alan verisi şifreli değil (olay yalnız kimlik taşır), tek düğüm broker.

## Considered Options

- **HTTP'de kalmak ve ADR-0071'e "yerel giden kutusu + anahtar zamansal bağımsızlığı sağlıyor" yazmak** (denetimin önerisi): Yusuf reddetti; kural istisnayı da sapma sayar.
- **Servis başına komut, direct exchange (`core.commands`):** microservices.io'nun orkestrasyon örneğine birebir uyar; yeniden yayım ve tekrar yalnız ilgili servise gider. Ama yeni exchange, giden kutusunda exchange ayrımı ve servis başına bağ ister; Yusuf olayın `core_event_outbox`'tan yayımlanmasını ve her servisin dinlemesini seçti. Hedefleme gerekirse geri dönülecek yol budur.
- **Adresleri olayda taşımak:** adres DLQ ve bekleme kuyruğu kopyalarında 14 güne kadar kalırdı (ADR-0071 karar 5).
- **Adresleri alan düzeyinde şifrelemek:** iki tarafta ortak anahtar ve döndürme; ADR-0104'te de reddedildi.
- **Servislerin `erasure_started`'ta hemen silmesi:** ayrı yayım adımı olmazdı, ama servisler kimlik kapanmadan ve core'un kendi adımlarından önce silerdi; CMS'in token penceresi korunmazdı; tamamlanma için yine cevap gerekirdi.
- **Servislerin core'u yoklaması** (Asynchronous Request-Reply'ın yoklama biçimi): üç yoklayıcı ve bir okuma ucu; broker cevabı zaten itebiliyor.
- **Geri yükleme tekrarında adresleri core'da kısa süre tutmak (tekrar talebi) ve olayı yeniden yayımlamak:** tekrar da broker'dan giderdi, ama ADR-0053'ün reddettiği süreli adres kaydının aynısıdır.
- **`erasure_failed` cevabı:** silmede isteğe özgü kalıcı hata bulunmadı; yapılandırma hatası geçicidir, DLQ alarmı ve zaman aşımı yakalar. Gerekirse sonradan eklenir.

## Kaynaklar

- Microsoft Learn, Saga distributed transactions pattern: https://learn.microsoft.com/en-us/azure/architecture/patterns/saga
- Microsoft Learn, Asynchronous Request-Reply pattern: https://learn.microsoft.com/en-us/azure/architecture/patterns/asynchronous-request-reply
- Microsoft Learn, Competing Consumers pattern: https://learn.microsoft.com/en-us/azure/architecture/patterns/competing-consumers
- Microsoft Learn, Claim-Check pattern: https://learn.microsoft.com/en-us/azure/architecture/patterns/claim-check
- Microsoft Learn, Publisher-Subscriber pattern: https://learn.microsoft.com/en-us/azure/architecture/patterns/publisher-subscriber
- microservices.io, Saga: https://microservices.io/patterns/data/saga.html
- microservices.io, Transactional outbox: https://microservices.io/patterns/data/transactional-outbox.html
- microservices.io, Idempotent consumer: https://microservices.io/patterns/communication-style/idempotent-consumer.html
- Enterprise Integration Patterns, Scatter-Gather: https://www.enterpriseintegrationpatterns.com/patterns/messaging/BroadcastAggregate.html
- Enterprise Integration Patterns, Correlation Identifier: https://www.enterpriseintegrationpatterns.com/patterns/messaging/CorrelationIdentifier.html
- RabbitMQ, Reliability Guide: https://www.rabbitmq.com/docs/reliability
- RabbitMQ, Consumer Acknowledgements and Publisher Confirms: https://www.rabbitmq.com/docs/confirms
- RabbitMQ, Dead Letter Exchanges: https://www.rabbitmq.com/docs/dlx

## Ek (2026-12-12): Geri yüklemeden sonra SkyNotify için önce eşleşen yedeklerden adresler okunur

Yukarıdaki “döküm çifti yoksa” ifadesi SkyNotify için geçerli değildir.
SkyNotify aynı `request_id` ile tekrar çağrıldığında önceki makbuzu döndürür.
Önce boş listeyle makbuz alınırsa daha sonra doğru adresler gönderilse bile
e-posta adresine bağlı kayıtlar kalabilir.

[Core'un mevcut HTTP tekrarında](https://github.com/skylab-kulubu/core-backend/blob/3c3bc508f3b6c7e4a6df1ad309242f7dd2c45134/docs/account-lifecycle.md#L184-L190)
ilk adım kuru koşudur. [Adresler eşleşen Core ve Keycloak yedeklerinden yalnız belleğe okunur](0053-erasure-is-replayed-after-a-restore-from-matching-backups.md).
Geri yükleme sırasında bu yedeklerin servis dökümüyle aynı turda ve en geç
servis dökümünün başlangıcında alındığı doğrulanır. Komut bu eşleşmeyi kendi
başına saptayamaz. Çift eksikse, eşleşmiyorsa veya ön denetimde kaynaklardan
biri okunamıyorsa hiçbir silme komutu gönderilmez.

| İki yedek açıldıktan sonra | SkyNotify için yapılacak işlem |
| --- | --- |
| Özne en az bir yedekte bulundu ve iki kaynaktan 0–3 farklı adres çözüldü | Bulunan adresleri `emails` dizisinde gönder. Gerçekten hiç adres çıkmadıysa `emails: []` geçerlidir. |
| Özne iki yedekte de bulunamadı (`subject_missing`) | Bu isteği otomatik gönderme. Yalnız bu hatadan sonra operatör ayrı bir adımda o istek için `emails: []` kullanabilir. Bu işlem yalnızca özne kimliğine bağlı verileri kapsar. |
| İstek için okuma hatası oluştu veya adres sınırı aşıldı (`addresses_unreadable`) | Bu isteği gönderme. Sorunu giderip adresleri yeniden çöz. |

Planlanan olay yolunda da aynı kurallar geçerlidir. SkyNotify'a borudan
aktarılacak her satır `request_id`, `subject_id` ve `emails` dizisini içerecek.
Gönderilmeyen istekler için satır üretilmeyecek. SkyMail silme için adres
kullanmadığından kendi tekrar satırında yalnız `request_id` ve `subject_id`
yeterlidir. `emails` alanı verilirse boş dizi olmalıdır.
