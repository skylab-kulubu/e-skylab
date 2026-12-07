---
status: accepted
---

# Kulüp adresinin takma adını Exchange'e SkyMail'in ayrı Exchange işçisi ekler ve kaldırır; komut RabbitMQ'dan gider ve adres taşımaz, işçi kaydı SkyMail'den kendi servis hesabıyla okur; işçinin Exchange'teki tek yetkisi `info@`'nun adreslerini yazmaktır

ADR-0100 karar 2'ye göre Club address `info@`'nun takma adıdır ve takma adı Exchange'e bir işletim sihirbazı ekler: YK adresi atar, SkyMail'in "Exchange planı"nı biri sihirbazla Exchange'e uygular, sonra YK "Exchange'te eklendi" der. Her atama bir insanın terminal başına geçmesini bekler; adres o arada `pending` kalır, kişi postasını göremez.

Takma ad Microsoft Graph'tan eklenemez: Exchange Online'da posta kutusunun adresleri (`proxyAddresses`) Graph'ta salt okurdur, yalnız Exchange Online PowerShell'in `Set-Mailbox -EmailAddresses`'ı yazar. Uygulama kimliğiyle PowerShell (app-only) Entra'da `Exchange.ManageAsApp` izni ister; ne yapabileceğini Exchange'in rol tabanlı yetkisi (RBAC) belirler. Graph uygulamalarını tek kutuya daraltan "RBAC for Applications" yalnız Graph ve EWS içindir ve yalnız `Application …` rollerini taşır; PowerShell cmdlet'lerini kapsamaz.

Karar (Yusuf, 2026-12-04): takma adlar Exchange'e kendiliğinden eklenir ve kaldırılır; kiracı geneli Exchange yönetici rolü verilmez, yetki en dar olandır. Komut RabbitMQ'dan gider (RabbitMQ sektörle tam uyumlu kullanılır). Adres mesajda taşınmaz: komut kimliğini taşır, işçi adresi SkyMail'den okur (claim check).

## Karar

1. **Takma adları ayrı bir işçi uygular.** `skymail-exchange-worker`, SkyMail'in deposundan ikinci bir imajdır. Veritabanı yoktur, Graph'a erişmez; Exchange'in güvendiği sertifika yalnız bu süreçte durur. SkyMail'in arka ucu Exchange'e erişmez. İşçi Go ile yazılır; Exchange'le konuşan kısım, sürümü sabit (imaj digest'li) PowerShell ve ExchangeOnlineManagement modülüyle uzun ömürlü bir alt süreçtir. Oturum yalnız tek cmdlet'le açılır (`Connect-ExchangeOnline -CommandName Set-Mailbox`); işçi hiçbir kutuyu okumaz. Değiştirilen tek kutu işçinin ayarındadır; komut işçiyi başka kutuya yönlendiremez. İşçi kulüp alan adı dışındaki ve ayrılmış adları (`info`, `postmaster`, `abuse` …) reddeder, kutunun birincil adresini kaldırmaz.

2. **Komut RabbitMQ'dan gider; ADR-0071 karar 2'ye (komutlar HTTP kalır) ve sapma 9'a istisnadır.** Komutun sonucu beklenir, ama onu bir kişi beklemez. Exchange yavaştır ve kısıtlar (throttling); işçinin kesintisi atamayı durdurmamalı, komut işçi dönene kadar kaybolmadan beklemelidir. Microsoft'un mikroservis iletişim rehberi zamansal bağımlılığı azaltmak için asenkron komut mesajını önerir.
   - SkyMail komutu adres geçişiyle aynı veritabanı işleminde giden kutusuna (`exchange_commands`, transactional outbox) yazar ve `skymail.commands` exchange'ine (direct) publisher confirms ve `mandatory` ile yayımlar. Bu exchange'in alternate exchange'i yoktur: yönlendirilemeyen komut geri döner, giden kutusunda kalır.
   - Komutlar `skymail.alias.add` ve `skymail.alias.remove`'dur (CloudEvents 1.0 ikili kip; ADR-0071'in katalog eki). Her adresin komutları sıralıdır: yalnız en eski bitmemiş komut yayımlanır, her komut artan bir `version` taşır. Komut oluşturulmasından 3 saat sonra geçersizdir (`expires_at`): işçi süresi geçmiş komutu uygulamaz ve cevaplamaz (karar 3'teki `410` gibi sonuçsuz ack; SkyMail'in süpürücüsü onu `expired` yapar). DLQ'dan geç geri alınan bir kaldırma, o arada yeniden atanmış adresi silemez.
   - İşçi `skymail.exchange` kuyruğunu (quorum, DLQ, gecikmeli yeniden deneme) prefetch 1 ve elle ack ile okur. Sonucu olaydır: `skymail.alias.added`, `skymail.alias.removed`, `skymail.alias.failed`, `skymail.events` exchange'ine (topic). `failed` yalnız adrese ya da komutun kendisine özgü kalıcı hatadır (adres başka alıcıda, kutunun birincil adresi, geçersiz ya da ayrılmış ad, kaydı komutun kendisi olmayan komut). Oturumun ve yapılandırmanın hatası (oturum açılamadı, sertifika, kutu bulunamadı, yazma kapsamı dışı, rolde olmayan cmdlet ya da parametre) sonuç değildir: geçici sayılır, bekleme kuyruklarından sonra DLQ'ya düşer ve DLQ alarmı ops'u çağırır; sonuç YK'ya adresin kusurlu olduğunu söylerdi. Sonuç broker'ca onaylanmadan komut ack'lenmez. Sonucun kimliği komutun kimliğinden belirlenimli türetilir (UUIDv5); aynı komut yeniden işlenirse aynı sonuç kimliği çıkar ve SkyMail tekrarı `(source, id)` ile eler. Geçici hata yeniden denenir, sonuç değildir.
   - SkyMail sonucu `skymail.alias` kuyruğundan tüketir; sonuç ile adres geçişi tek işlemdedir. `added` elle "Exchange'te eklendi" demenin aynı geçişini yürütür (üyelik denetimi, Club e-mail eşitlemesi, bildirim dahil).
   - ADR-0071 karar 2 öbür komutlar için aynen geçerlidir (~~Erasure command~~ 2026-12-07'den beri RabbitMQ'dan gider, ADR-0106; posta ve bildirim gönderimi).

3. **Komut adres taşımaz (claim check).** Komutun verisi yalnız `version` ve `expires_at`'tir; CloudEvents `id`'si giden kutusu satırının kimliğidir. İşçi komutun kaydını SkyMail'in `GET /v1/exchange-commands/{id}` ucundan okur:
   - Uç uygulama iznidir (ADR-0101): yalnız `skymail-exchange-worker` istemcisinin servis hesabının (client credentials; `azp` = `client_id`), `skymail` için verilmiş ve `skymail` istemcisinin `skymail:exchange` rolünü taşıyan token'ı kabul edilir. Rol yalnız bu servis hesabına doğrudan verilir; kişinin token'ı rolü taşısa da reddedilir. Uç API belgesinde "Uygulama izni" olarak durur.
   - Yalnız canlı komut cevaplanır (bekliyor ya da yayımlandı, süresi geçmedi): kimlik, işlem, adres, sürüm. Cevaplanmış, geri alınmış ya da süresi geçmiş komut `410` döner; işçi hiçbir şey uygulamaz ve sonuç yollamaz. SkyMail'in tanımadığı komut `404` döner ve sonuçsuz DLQ'ya gider. İşçi kaydın komutun kendisi olduğunu (kimlik, işlem, sürüm) denetler.
   - Böylece kuyrukta, DLQ'da, bekleme kuyruklarında ve günlüklerde adres yoktur; kişinin hesabı silindiğinde silme isteğinin kuyruklara ulaşması gerekmez (ADR-0071 karar 5). Sonuçta da adres yoktur. İşçinin tuttuğu tek kişisel veri, o an uyguladığı komutun adresidir; günlüğe ve metriğe yazılmaz.

4. **İşçinin Exchange yetkisi yalnız `info@`'nun adresleridir.**
   - Entra'da ayrı uygulama kaydı: yalnız sertifika (özel anahtar OpenBao'da, ADR-0049; Graph uygulamasınınkinden ayrı), client secret yok. Tek izni `Office 365 Exchange Online` → `Exchange.ManageAsApp` (Application) ve yönetici onayıdır; Entra dizin rolü (Exchange Administrator ya da başkası) verilmez.
   - Exchange'te yetki Microsoft'un app-only PowerShell için önerdiği yolla verilir: uygulamanın hizmet sorumlusu (`New-ServicePrincipal`) yalnız bir özel rol grubunun üyesidir (`Add-RoleGroupMember`). Rol grubunun tek rolü `Mail Recipients`'tan türetilmiş özel bir roldür: içinde yalnız `Set-Mailbox` vardır, parametreleri yalnız `-Identity` ve `-EmailAddresses`'tır (ortak parametreler dışında). `Get-Mailbox` yoktur: Exchange RBAC'ta okuma kapsamı rolden gelir ve kiracı genelidir, `-Identity` sınırı da listelemeyi engellemez; işçinin okuması gerekmez. Rol grubunun yazma kapsamı (`CustomRecipientWriteScope`) yalnız `info@`'yu kapsayan bir yönetim kapsamıdır.
   - İşçi kutuyu okumadığı için "zaten var / zaten yok" Exchange'in cevabından gelir: var olan adresi eklemek ya da olmayanı kaldırmak hatasız biter ve "hiçbir ayar değişmedi" uyarısı verir. İşçi `Set-Mailbox`'ın başarısını ya da hatasını sonuç sayar; sonraki durumu ayrıca okumaz, SkyMail'in Graph tarafına da bunun için izin verilmez.
   - RBAC for Applications belgesi "uygulamalar rol grubunun üyesi olamaz" der; app-only PowerShell belgesinin "Option 2"si ise hizmet sorumlusunu özel rol grubuna ekler. İlki `Application …` rolleri (Graph, EWS) içindir; işçi ikincisini izler. İkisinin bu kiracıda gerçekten böyle davrandığını kurulum sihirbazının sınaması ölçer.
   - Kurulum sihirbazı bunu işçinin imajı ve gerçek kimliğiyle sınar: `info@` dışındaki bir kutuya yazma ve izinsiz bir parametre reddedilmeli; `info@`'ya bir sınama takma adı eklenip kaldırılabilmeli, aynı ekleme ve kaldırma ikinci kez hatasız bitmelidir (idempotent). İkinci değişiklik hata verirse kurulum durur ve "zaten var / zaten yok" sınıflaması yeniden ele alınır.

5. **Bırakma Exchange'e dokunmaz.** ADR-0100'e göre bırakılan adresin takma adı 12 ay kalır ve o sürede gelen posta sahipsizdir. Yalnız YK'nın takma adın kaldırılmasını istemesi (`removed`) kaldırma komutu üretir; bekleyen bir atamanın geri alınması, komut yola çıkmışsa onu geri alan bir kaldırma komutu üretir.

6. **Elle yol yedek kalır.** `EXCHANGE_ALIAS_MODE=manual|auto`, varsayılan `manual`. `manual`'da komut yazılmaz; Exchange planı ve YK'nın onayı bugünkü gibi çalışır. Elle uçlar `auto`'da da çalışır. Geri dönüş `manual` ve işçinin durdurulmasıdır; kuyruktaki komutlar süresi dolunca uygulanmaz.

7. **RabbitMQ kullanıcıları en dar izinle (ADR-0071 karar 7).** İşçinin kullanıcısı yalnız `skymail.exchange`'i okur; yalnız `skymail.events`'e (konu izni yalnız `skymail.alias.added|removed|failed`) ve kendi bekleme exchange'ine yazar; configure yoktur. SkyMail'in kullanıcısı `skymail.commands`'a yazar ve `skymail.alias`'ı okur. Topolojiyi ops kurar.

8. **Sözleşme iki yönlüdür.** SkyMail'in `asyncapi.json`'u komutları `send`, sonuçları `receive`; işçinin belgesi komutları `receive`, sonuçları `send` olarak yazar. İkisi aynı depodadır; CI her yöndeki örnekleri öbür tarafın şemasına ve çözücüsüne karşı denetler (ADR-0071'in katalog eki).

## Consequences

- **ADR-0100 karar 2:** "ekleme ve kaldırma işletim sihirbazıyla yapılır; uygulamaya Exchange yönetici rolü verilmez" maddesi değişir: takma adı işçi ekler ve kaldırır; Graph uygulamasına yine Exchange yönetici rolü verilmez, işçinin yetkisi karar 4'teki gibi yalnız `info@`'nun adresleridir. Sihirbaz ve elle onay yedektir.
- **ADR-0071:** karar 2 ve sapma 9'a bu komutlar için istisna. Karar 5 (olayda e-posta yok) claim check ile korunur. Yeni exchange'ler `skymail.commands` ve `skymail.events`, kuyruklar `skymail.exchange` ve `skymail.alias` (DLQ ve bekleme kuyruklarıyla), işçinin bekleme exchange'i.
- **ADR-0101:** yeni uygulama izni `skymail:exchange` (`skymail` istemcisinde), yalnız `skymail-exchange-worker`'ın servis hesabında; yeni uç `GET /v1/exchange-commands/{id}`.
- **Keycloak:** yeni gizli istemci `skymail-exchange-worker` (yalnız client credentials, rol kapsamı yalnız `skymail:exchange`) ve rol; reconcile ile production ve sandbox realm'lerinde.
- **ops:** RabbitMQ topolojisi ve kullanıcısı; işçinin Dokploy uygulaması; işçinin sertifikası (iki yıl) ve Keycloak sırrı OpenBao'da. Sertifikanın bitişi metriktir (`skymail_exchange_certificate_expiry_timestamp_seconds`).
- **Sandbox:** kiracı tektir; sandbox'ta işçi sahte kipte (bellek içi takma ad kümesi) koşar, gerçek `info@`'ya yalnız production dokunur.
- **Kurulum sırası:** Keycloak istemcisi ve RabbitMQ topolojisi, sonra Exchange kimlikleri ve sınaması, sonra işçi; SkyMail önce `manual` kalır, işçi production'da sınamayı geçince `auto`.
- **CONTEXT.md:** Club address tanımında takma adı ekleyen artık işçidir.

## Endüstri uygulamasıyla karşılaştırma

Karşılaştırılan: Microsoft Learn (Exchange Online app-only PowerShell, Exchange RBAC, Azure Architecture Center desenleri), CloudEvents, RabbitMQ belgeleri.

**Uyanlar:**
- App-only Exchange Online PowerShell için Microsoft'un önerdiği yol: `Exchange.ManageAsApp` + yönetici onayı, hizmet sorumlusu, cmdlet'leri ve parametreleri daraltılmış özel rol, yazma kapsamıyla alıcıları sınırlayan rol grubu ("Option 2"). Sertifikayla kimlik, client secret yok.
- En az yetki: cmdlet (yalnız `Set-Mailbox`, okuma yok), parametre ve alıcı düzeyinde daraltma; oturum yalnız o cmdlet'le açılır; hedef kutu ayardadır, mesajda değildir.
- Claim check deseni (Azure Architecture Center): mesaj büyük ya da hassas veriyi değil, ona ulaşan anahtarı taşır; alıcı veriyi sahibinden okur. Microsoft Graph'ın temel değişiklik bildirimi de yalnız kimlik taşır, uygulama kaynağı okur (ADR-0071'in core.events eki).
- Asenkron komut mesajı ve sonucun olay olarak dönmesi (Microsoft'un mesajlaşma rehberi: komut en az bir kez teslim edilmeli, alıcıyı bilen tek tüketicili kuyruk).
- Transactional outbox, publisher confirms, elle ack, idempotent tüketici ve belirlenimli sonuç kimliği; DLQ ve gecikmeli yeniden deneme (ADR-0071 ekleri).
- Uygulama izni ile korunan servis ucu (Microsoft Graph application permission; ADR-0101).

**Sapmalar:**
1. **İşçi değişiklikten sonraki durumu okumaz.** Exchange RBAC'ta okuma kapsamı rolden gelir ve kiracı genelidir; daraltılamadığı için işçiye okuma yetkisi hiç verilmez. Yazmanın sonucunu `Set-Mailbox`'ın başarısı ya da hatası verir, "zaten var / zaten yok" Exchange'in uyarısından çıkar. Değişikliği ayrıca okuyarak doğrulama yoktur; Set-Mailbox'ın aynı değişikliği ikinci kez nasıl karşıladığını kurulum sınaması gerçek kiracıda ölçer.
2. **Yönetilen kimlik yerine sertifika.** Microsoft, Azure'da koşan iş yükü için yönetilen kimliği önerir; işçi Azure dışında koştuğu için sertifika kullanılır (Microsoft'un Azure dışı için gösterdiği yol). Sertifika iki yılda bir elle yenilenir.
3. **Claim check'in deposu ayrı bir blob değil, yayıncının kendi API'sidir.** Kayıt yalnız komut canlıyken okunabilir, sonra uç 410 döner; desenin "veri silinmeden önce okunmalı" kuralının karşılığıdır.
4. **Alan verisinin şifrelenmesi (CloudEvents SHOULD) yine yok;** ama komut ve sonuç yalnız kimlik taşır (ADR-0071'in katalog ekindeki açık madde aynen kalır).

## Considered Options

- **Bugünkü elle yol** (Exchange planı, sihirbaz, YK onayı): yedek olarak kalır; her atama bir insanı bekletir.
- **Arka ucun Exchange'e kendisinin yazması:** Exchange'in güvendiği sertifika, posta okuyan ve gönderen servisle aynı süreçte olurdu; en az yetkiye aykırı.
- **Arka uçtan işçiye HTTP komutu (ADR-0071 karar 2):** işçinin kesintisi ya da Exchange'in kısması atamayı o an başarısız kılar; yeniden deneme, sıra ve geç teslim arka uca kalırdı. Kuyruk bunları broker'da verir.
- **Adresin alan düzeyinde şifrelenmesi (AES-256-GCM, arka uç ile işçide ortak anahtar):** ilk tasarımdı. İki serviste aynı sır, anahtar döndürme ve adresin şifreli de olsa kuyruk ve DLQ kopyalarında kalması gerekir; claim check bunların hiçbirini istemez.
- **Graph ile takma ad:** desteklenmiyor; `proxyAddresses` Graph'ta salt okur.
- **Kiracı geneli Exchange Administrator ya da `Mail Recipients` rolünün kendisi:** bütün alıcılara yazma yetkisi; reddedildi.
- **RBAC for Applications ile özel rol (`New-ManagementRoleAssignment -App … -CustomResourceScope`):** desteklenmiyor; bu yol yalnız `Application …` rollerini (Graph, EWS) taşır.

## Kaynaklar

- Microsoft Learn, App-only authentication in Exchange Online PowerShell and Security & Compliance PowerShell: https://learn.microsoft.com/en-us/powershell/exchange/app-only-auth-powershell-v2
- Microsoft Learn, Role Based Access Control for Applications in Exchange Online: https://learn.microsoft.com/en-us/exchange/permissions-exo/application-rbac
- Microsoft Learn, New-ManagementRole: https://learn.microsoft.com/en-us/powershell/module/exchange/new-managementrole
- Microsoft Learn, Set-ManagementRoleEntry: https://learn.microsoft.com/en-us/powershell/module/exchange/set-managementroleentry
- Microsoft Learn, New-RoleGroup (`CustomRecipientWriteScope`): https://learn.microsoft.com/en-us/powershell/module/exchange/new-rolegroup
- Microsoft Learn, Get-ManagementRoleAssignment (`WritableRecipient`): https://learn.microsoft.com/en-us/powershell/module/exchange/get-managementroleassignment
- Microsoft Learn, Claim-Check pattern: https://learn.microsoft.com/en-us/azure/architecture/patterns/claim-check
- Microsoft Learn, Asynchronous messaging options (commands and events): https://learn.microsoft.com/en-us/azure/architecture/guide/technology-choices/messaging
- Microsoft Learn, Interservice communication in microservices: https://learn.microsoft.com/en-us/azure/architecture/microservices/design/interservice-communication
- Microsoft Learn, Transactional outbox pattern: https://learn.microsoft.com/en-us/azure/architecture/databases/guide/transactional-outbox-cosmos
- CloudEvents AMQP Protocol Binding: https://github.com/cloudevents/spec/blob/main/cloudevents/bindings/amqp-protocol-binding.md
- RabbitMQ, Access Control (topic authorisation): https://www.rabbitmq.com/docs/access-control
