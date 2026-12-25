---
status: accepted
---

# SkyMail ayrı bir üründür; YK üyesinin kulüp adresi info@'nun takma adıdır, kişi yalnız kendi adresinin postasını görür, info@ ve sahipsiz postayı bütün YK yönetir

_Güncelleme (2026-12-03): YK kulüp adresini herhangi bir üyeye verebilir; etkin adres kişinin hesabına salt okur **Club e-mail** olarak yazılır ve girişte kullanılır, hesap postaları oraya gitmez. Aşağıdaki ekle değişenler: karar 2'deki "Her YK üyesine bir Club address verilir" cümlesi ve "girişte ve hesap postalarında kullanılmaz" cümlesinin yalnız giriş kısmı (hesap postası kısmı aynen kalır); karar 3'ün başlığındaki "kaynak YK grubudur" ile maddelerindeki "Yalnız YK altındaki kişiye adres atanır", "YK üye listesi" (artık `UYELER` üye listesi) ve "Kişi YK'dan çıkınca (gece denetimi) adres bırakılır" (YK'dan çıkışta YK'ya sorulur; üyelikten çıkış ve hesap silme bırakır); karar 6'daki "`skymail:use` sahibi yalnız kendi adresinin iletilerini görür" (etkin adres sahibi görür) ve DK'nın okuduğu "her YK üyesinin kişisel görünümü" (artık her adres sahibininki). Ayrıntı aşağıdaki ekte._

_Güncelleme (2026-12-04): Üyelikten ve YK'dan çıkış SkyMail'e core'un `core.events` olayıyla gelir; denetim güvenlik ağı olarak kalır. Ayrıntı en alttaki ekte._

_Güncelleme (2026-12-04): Karar 2'deki "takma adı işletim sihirbazı ekler ve kaldırır" maddesi ADR-0104 ile değişti: takma adı SkyMail'in Exchange işçisi, RabbitMQ'dan gelen ve adres taşımayan komutla ekler ve kaldırır; işçinin Exchange yetkisi yalnız `info@`'nun adresleridir. Sihirbaz ve YK'nın elle onayı yedektir._

_Güncelleme (2026-12-06): Kulüp adreslerini ADMIN de yönetir, posta okumadan. Adres yönetimi `skymail:manage`'den ayrı bir role (`skymail:addresses`, ADMIN ve YK) geçti; `skymail:manage` ekip kutusu için yalnız YK'da kalır. Değişenler: karar 6'daki "Roller YK ve DK köklerine eşlenir" (artık ADMIN kökü de yalnız `skymail:addresses`'i alır) ve 2026-12-03 ekinin 1. maddesindeki "Atama, Adresler ekranı … yalnız YK'nındır (`skymail:manage`)" (Adresler artık YK'nın ve ADMIN'indir; "info@ / Sahipsiz" yalnız YK'nın). Ayrıntı en alttaki ekte._

YK üyeleri kulüp adına dışarıyla yazışıyor (sponsor, okul, etkinlik ortakları), ama kişisel bir `@yildizskylab.com` adresleri yok. Kulübün genel adresi `info@yildizskylab.com` kutusudur.

Exchange bir kutuya birden çok adres (takma ad, `proxyAddresses`) tanımlamaya izin verir. Kiracı geneli `SendFromAliasEnabled` açıkken takma ada gelen postada takma ad korunur ve kutu takma addan gönderebilir. Microsoft Graph ile takma addan gönderme belgede yok. Kiracıda 2026-11-24'te yapılan deneme:

- Graph JSON `sendMail` ile `from` = takma ad çalışıyor: gönderilmiş ve gelen kopya ile `Return-Path` takma ad.
- `createReply`'da `from` yazılırsa takma ad, yazılmazsa `info@` çıkıyor. Yanıtın `conversationId`'si asıl iletiden ayrı; `In-Reply-To` asıl iletiyi gösteriyor.
- Bcc ile gelen postada takma ad hiçbir başlıkta yok; yalnız Bcc olduğu işaretleniyor.
- DKIM ve DMARC hizalı. `info@` 100 GB'lık bir kullanıcı kutusu; kiracının dış alıcı sınırı günde 10.000.
- Graph'ta klasöre özel sorgular eski sonuç dönebiliyor.

Deneme bitince kiracı eski hâline döndü (`SendFromAliasEnabled` kapalı, geçici kayıt ve takma adlar kaldırıldı).

SkyNotify Graph'ı gönderen kutuları ve NDR okuma için kullanıyor (ADR-0072, ADR-0073); onun kaydı `info@`'yu okumaz (ADR-0073 karar 1). "SkyMail" adı ve `skymail` teknik adları ADR-0091 ile bu ürüne geçti; SkyNotify'ın taşıması 2026-11-26'da bitti.

Karar (2026-11-24: ortak kutu yöntemi, ayrı ürün ve ayrı arka uç, `mail.` adresi, tam posta istemcisi kapsamı, info@ ve sahipsiz postayı bütün YK'nın yönetmesi, süresiz saklama, 12 ay adres karantinası; DK salt okur, ADR-0077'nin genel kuralı. 2026-12-02: posta arayüzü parçaları ürünün ön yüzünde):

1. **Ürün.** SkyMail ayrı bir üründür: `mail.yildizskylab.com` (sandbox `sandbox-mail.`), kendi ön yüzü (`skymail-frontend`), kendi arka ucu (`skymail-backend`), veritabanı (ortak Postgres konteynerinde ayrı veritabanı ve iki login'li rol, öbür servislerle aynı kalıp, ADR-0050), Keycloak istemcisi (`skymail`), Microsoft 365 uygulama kaydı, CI ve yayın hattı. SkyNotify'ın içine girmez. `mail.` adı ADR-0090'daki silmeden sonra bu ürüne verilir. Yeni depolar ADR-0091 karar 6'daki koşullar tutunca açılır: eski adla kalan imaj paketleri ve dağıtımlar kalkmıştır.
2. **Kulüp adresi.** Her YK üyesine bir Club address verilir: `ad.soyad@yildizskylab.com` (Türkçe harfler ASCII'ye, küçük harf), `info@`'nun takma adı. Ayrı kutu ya da hesap açılmaz. Club address ne Primary ne Personal e-mail'dir (ADR-0044); girişte ve hesap postalarında kullanılmaz. Kulübün işlev adresleri (`info`, `postmaster`, `abuse`, `noreply`, `yk`, `dk` gibi) kişiye verilmez.
3. **Eşleme bu üründedir, kaynak YK grubudur.**
   - Adres ile kişi (`sub`) eşlemesi `skymail` veritabanındadır. Yalnız YK altındaki kişiye adres atanır. YK üye listesi ve adı core'un kullanıcı okuma uçlarından gelir (ADR-0071 karar 3, ortak platform hizmeti), servis istemcisinin kendi token'ıyla; servise Keycloak yönetim yetkisi verilmez.
   - Takma adı Exchange ekler ve kaldırır; uygulamaya Exchange yönetici rolü verilmez, ekleme ve kaldırma işletim sihirbazıyla yapılır.
   - Kişi YK'dan çıkınca (gece denetimi) adres bırakılır; takma ad Exchange'te kalır, 12 ay başkasına verilmez ve o sürede gelen posta sahipsizdir. Aynı kişi dönerse geri alabilir.
4. **Yetki ayrı bir uygulama kaydıyla.**
   - Kayıt `skylab-skymail`: tek kiracı, yalnız sertifika, client secret yok; özel anahtar sır deposunda (ADR-0049).
   - Exchange RBAC for Applications: `Application Mail.ReadWrite` ve `Application Mail.Send`, yalnız `info@`'yu kapsayan bir yönetim kapsamıyla. Entra'da Application izni ve admin consent yok.
   - SkyNotify'ın `skymail-posta` kaydı değişmez.
   - `SendFromAliasEnabled` kiracıda açılır. Önce SkyNotify'ın posta akışı kuralına ve NDR okuyucusuna etkisi denetlenir; SkyNotify'ın gönderen adresleri kutuların birincil adresi olmalıdır, yoksa açılınca gönderen adresi değişir.
5. **Okuyucu.**
   - `info@`'yu kutu geneli ileti listesiyle ve alınma zamanı aralığıyla yoklar (tek okuyucu, değişmez kimlik, örtüşen pencere ve gece uzlaştırması). Klasör sorgusu, delta ve Graph araması kullanılmaz.
   - Konuşma `In-Reply-To` / `References` ile ürünün kendi tablosunda kurulur; Exchange `conversationId` kullanılmaz.
   - Arama ürünün kendi tam metin dizinindedir (konu, adresler, gövdenin düz metni); ekler dizinlenmez.
6. **Sınıflama ve görünümler.**
   - İleti sırayla: ürünün gönderdiği iletinin işareti; kulüp adresinden gönderen; To/Cc'deki etkin kulüp adresi; yanıt zinciri. Bunlar kişinin "Benim postalarım"ına düşer. Bir ileti hem kişiye hem `info@`'ya gelmişse ikisinde de görünür.
   - Bırakılmış adrese gelen, sahibi bulunamayan (Bcc dahil) ve `info@`'ya gelen ileti "info@ / Sahipsiz" ekip kutusuna (Team inbox) düşer.
   - `skymail:use` sahibi yalnız kendi adresinin iletilerini görür; okundu, yıldız, arşiv ve çöp kişi başınadır. `skymail:manage` sahibi (bütün YK) ekip kutusunu görür, yanıtlar, kişiye atar; oradaki durum ekip için tektir. Roller YK ve DK köklerine eşlenir (ADR-0076).
   - Ayrım bir düzen ayrımıdır ve ürünün ekranındadır: kutu bütün YK'nındır, Outlook'ta bütün iletiler görünür.
   - DK, ADR-0077'nin genel kuralıyla her şeyi salt okur görür (`skymail:read`): her YK üyesinin kişisel görünümü ve ekip kutusu dahil. Yazma uçları DK'yı reddeder, arayüz yazma düğmelerini göstermez; DK'nın açması kimsenin okundu durumunu değiştirmez. DK'nın her ileti ve ek açışı ürünün denetim kaydına yazılır.
   - Rol öneki: `skymail:` ADR-0091 ile bu ürüne geçen addır; yeni istemcilerin öneksiz rol kuralının istisnasıdır.
7. **Gönderim.**
   - Yeni posta JSON taslak + `send`; yanıt, tümünü yanıtla ve ilet `createReply`, `createReplyAll`, `createForward` ile. `from` her zaman açıkça yazılır: kişinin adresi ya da ekip kutusunda `info@`. MIME yolu kullanılmaz.
   - Taslaklar `info@`'nun Taslaklar klasöründedir; sahibi ürünün tablosundadır. Kişisel taslağı yalnız sahibi, `info@` taslağını bütün YK görür.
   - Her gönderimden sonra gönderilmiş kopyanın `from`'u okunur; beklenen adres değilse alarm verilir. Davranış belgesiz olduğu için denetim kalıcıdır.
   - Kutu sınırları ortaktır; kişi başına günlük alıcı, dakikalık ileti ve ileti başına alıcı sınırı konur. Toplu posta SkyNotify'dan gider.
   - İmza kişi başına birdir; `info@` için bütün YK'nın düzenlediği bir ekip imzası vardır.
8. **Bildirim.** Yeni posta bildirimi kişinin Primary e-mail'ine SkyNotify ile gider (ADR-0070): varsayılan günde bir özet, kişi anlık ya da kapalı seçebilir. Bildirim gövde ve ek taşımaz. Kulüp adresinden kişinin kendi adresine yönlendirme yoktur.
9. **Saklama.** `info@`'daki posta süresiz tutulur; ürün hiçbir iletiyi silmez, "çöp" yalnız görünümden kaldırır. Ürünün indeks ve durum satırları ileti durdukça kalır. Hesap silmede (ADR-0051) kişinin erişim, durum, imza ve bildirim satırları ile taslakları silinir; iletileri sahipsiz olur, adresi bırakılır. Kutunun boyutu izlenir.
10. **Sandbox gerçek kutuya bağlanmaz.** Kiracı tek olduğu için sandbox ve e2e testleri sahte Graph ile koşar.
11. **Posta arayüzünün parçaları ürünün ön yüzündedir.** Klasör menüsü, ileti satırı, konuşma ve okuma bölmesi, güvenli HTML çerçevesi, alıcı girişi, yazma penceresi ve ek çipi `skymail-frontend`'in içinde, skylcn-ui 0.3.0'ın var olan parçalarıyla yazılır; skylcn-ui'ye posta parçası eklenmez. Başka bir ürün aynı parçaya ihtiyaç duyarsa skylcn-ui'ye taşınması o zaman konuşulur.

## Consequences

- **ADR-0090'a not:** `mail.` adı silindikten sonra SkyMail'e verilir. Eski SkyNotify postalarındaki `mail.` konsol bağlantıları yönlendirilmez; SkyMail'in giriş ya da 404 sayfasına düşer.
- **ADR-0073 karar 1 değişmez;** `info@` ayrı kayıtla okunur.
- **ADR-0062'ye satırlar:** kulüp postası süresiz; ürün indeksi iletiyle birlikte; bırakılan adres 12 ay; denetim kaydı 3 yıl.
- **ADR-0044'e not:** Club address üçüncü bir e-posta türüdür.
- **CONTEXT.md'ye terimler:** Club address, Club mailbox (`info@`), Team inbox ("info@ / Sahipsiz"), Unowned message.
- **Kiracı geneli ayar:** `SendFromAliasEnabled` bütün kutuları etkiler; SkyNotify kutularına takma adla gelen postada takma ad artık birincil adrese çevrilmez. Belirli adrese bakan posta akışı kuralları ve birincil adresle yapılan ileti izi aramaları takma adı göstermeyebilir; açıldıktan sonra SkyNotify'ın yönlendirme kuralı takma adla bir kez sınanır.
- **Belgesiz davranışa bağlılık:** Microsoft Graph'ta takma addan göndermeyi değiştirirse posta `info@`'dan çıkar; gönderim sonrası denetim ilk iletide yakalar.
- **Süresiz saklama ve 100 GB:** kutu dolmaya yaklaşınca çevrimiçi arşiv ya da eklerin dışa alınması ayrıca kararlaştırılır.
- **Ortak sınır:** kutu başına günlük ve dakikalık sınırlar bütün YK'ya ortaktır.
- **Posta parçaları paylaşılmaz:** başka bir ürün posta görünümü isterse parçaları kopyalamak yerine skylcn-ui'ye taşımak gerekir.
- **İlk sürümde yok:** kurallar, süzgeçler, etiketler, zamanlanmış gönderim, gönderimi geri alma, otomatik yanıt, takvim, kişiler, mobil uygulama, IMAP/SMTP erişimi, Graph değişiklik bildirimleri.
- **Uygulama durumu (2026-12-26):** yazıldı ve `mail.yildizskylab.com`'da kullanımdadır ([skymail-backend](https://github.com/skylab-kulubu/skymail-backend), [skymail-frontend](https://github.com/skylab-kulubu/skymail-frontend)).

## Endüstri uygulamasıyla karşılaştırma

Karşılaştırılan: Outlook web, Gmail, Front.

**Uyanlar:**
- Temel posta işleri: gönder ve al, Kime/Bilgi/Gizli, yanıtla, tümünü yanıtla, ilet, ekler, otomatik kaydedilen taslak, imza, okundu ve yıldız, arşiv, çöp, konuşma görünümü, arama.
- Takma addan gönderme: Outlook web'in takma addan gönderme özelliği ve Gmail'in "Send mail as"ı.
- Ortak kutuda kişiye atama ve ekip imzası: Front'un ekip kutusu.
- Ekip kutusunda durumun ekip için tek olması: Outlook paylaşılan kutusu.

**Sapmalar:**
1. **Kişisel adres ortak kutunun takma adıdır.** Outlook web, Gmail ve Front'ta kişisel adres kendi kutusudur. Gerekçe: adres kulübün yazışması içindir; YK her sezon değişir, yazışma kulüpte kalır ve devir için kutu taşımak gerekmez.
2. **"Benim postalarım" ayrımı yalnız ürünün ekranındadır.** Kutuyu Outlook'tan açan YK üyesi bütün iletileri görür. Gerekçe: kutu bütün YK'nındır; ayrım düzen içindir.
3. **Bcc ile gelen posta kişiye bağlanamaz;** ekip kutusuna düşer. Gerekçe: Exchange takma adı hiçbir başlıkta bırakmıyor.
4. **Hiçbir ileti silinmez.** Outlook ve Gmail çöpü 30 günde boşaltır; burada "Çöpü boşalt" yalnız görünümden gizler. Gerekçe: kulübün yazışma arşivi; kutunun boyutu izlenir.
5. **Takma addan gönderme Graph'ta belgesizdir;** gönderim sonrası denetim kalıcıdır.
6. **Konuşma Exchange'in `conversationId`'si yerine başlıklarla kurulur.** Gerekçe: denemede yanıt asıl iletiden ayrı `conversationId` aldı.
7. **Posta parçaları ortak bileşen kitaplığında değil, üründedir.** Bileşen kitaplıkları genelde paylaşılan parçaları toplar. Gerekçe: bugün tek tüketici var ve parçalar ürünle birlikte değişiyor.

## Considered Options

- **Her YK üyesine ayrı kutu.** Seçilmedi: kişi başına kutu ve hesap, sezon değişiminde devir işi; yazışma kişide kalır.
- **Yalnız alma** (adres kişinin kendi postasına yönlendirilir). Seçilmedi: kulüp adresinden yanıt verilemez.
- **SkyNotify'ın içinde.** Seçilmedi: SkyNotify bildirim servisidir ve çok servis onu çağırır; `info@`'yu okuyup yazabilen sertifika ayrı bir serviste durur.
- **SkyNotify'ın uygulama kaydına `info@`'yu eklemek.** Seçilmedi (ADR-0073 karar 1).
- **Hazır ekip kutusu ürünü** (Front, Help Scout). Seçilmedi: koltuk başı ücret, kimlik Keycloak dışında, DK'nın salt okur kuralı uygulanamaz.
- **Graph delta, klasör sorgusu ya da `$search` ile okuma.** Seçilmedi: denemede klasör sorguları eski sonuç döndü.
- **Graph ve sertifika kodu için paylaşılan Go modülü.** Seçilmedi: tek paket ve iki tüketici için ayrı depo ve sürüm işi; kod kopyalanır, üçüncü tüketici çıkarsa modüle çıkarılır.
- **Tek depo (Next.js ve Go birlikte).** Seçilmedi: kulübün bütün ürünleri iki depodur; CI, yayın ve dağıtım kalıpları hazır.
- **Posta parçalarını skylcn-ui'ye koymak.** Seçilmedi (karar 11).

## Kaynaklar

- Microsoft Learn, Set-OrganizationConfig (`-SendFromAliasEnabled`): https://learn.microsoft.com/en-us/powershell/module/exchangepowershell/set-organizationconfig
- Microsoft Tech Community, Sending from email aliases – General Availability: https://techcommunity.microsoft.com/blog/exchange/sending-from-email-aliases-%E2%80%93-general-availability/4562543
- Microsoft Graph, user: sendMail: https://learn.microsoft.com/en-us/graph/api/user-sendmail?view=graph-rest-1.0
- Microsoft Graph, Send Outlook messages from another user: https://learn.microsoft.com/en-us/graph/outlook-send-mail-from-other-user
- Microsoft Learn, RBAC for Applications in Exchange Online: https://learn.microsoft.com/en-us/exchange/permissions-exo/application-rbac
- Microsoft Learn, Exchange Online limits: https://learn.microsoft.com/en-us/office365/servicedescriptions/exchange-online-service-description/exchange-online-limits
- Microsoft Learn, Add or remove email addresses for a mailbox: https://learn.microsoft.com/en-us/exchange/recipients-in-exchange-online/manage-user-mailboxes/add-or-remove-email-addresses
- ADR-0044 (iki e-posta), ADR-0049 (sır deposu), ADR-0050 (iki giriş rolü), ADR-0051 (hesap silme), ADR-0062 (saklama), ADR-0070 (iletişim servisi), ADR-0071 (servisler arası kurallar), ADR-0072, ADR-0073 (gönderen kutuları ve NDR), ADR-0076 (rol grupları), ADR-0077 (DK), ADR-0090 (alan adları), ADR-0091 (SkyNotify adı).

## Ek (2026-12-03): kulüp adresi her üyeye verilebilir; etkin adres hesaba Club e-mail olarak yazılır ve girişte kullanılır

Kulüp adresini kullanan kişi SKY LAB'e bu adresle de girebilsin ve adresini hesabında görsün diye etkin adres kişinin hesabına yazılır. Adres yine `info@`'nun takma adıdır; bu yüzden hesap postası oraya gitmez.

1. **Kime verilir.** YK, kulüp adresini herhangi bir üyeye (Member, `UYELER`) verebilir; kişinin hesabı açık olmalıdır. Genelde YK üyesine verilir. Kişi başına bir etkin adres vardır. Atama, Adresler ekranı ve "info@ / Sahipsiz" yine yalnız YK'nındır (`skymail:manage`); DK yine her şeyi salt okur görür (`skymail:read`).
2. **"Benim postalarım" adresle açılır.** Etkin adresi olan kişi, rolü ne olursa olsun kendi adresinin postasını görür ve yazar; `skymail:use` gerekmez. Adres bırakılınca erişim hemen biter. `skymail:use` YK'nın ürüne girişi olarak kalır (adresi olmayan YK üyesi "Adresin henüz atanmadı." görür).
3. **Etkin adres hesaba yazılır: Club e-mail.** Adres `active` olunca kişinin Keycloak hesabına `clubEmail` özniteliği olarak yazılır. Kişi ve yöneticiler değiştiremez; Hesap Merkezi'nde salt okur görünür. Adres etkin değilse (beklemede, bırakılmış ve 12 ay karantinada, serbest, kaldırılmış) hesapta yoktur; bırakılınca silinir. Token'a claim olarak girmez: SkyMail adresi kendi tablosundan bilir, Hesap Merkezi kimlik okumasından alır, öbür servislerin bilmesi gerekmez (ADR-0044).
4. **Yazan SkyMail'dir, Keycloak eklentisindeki dar bir uçla.** Keycloak'ta öznitelik bazlı yönetim yetkisi yoktur; kullanıcı yönetim rolü bütün hesabı açar. Bu yüzden SKY LAB Keycloak eklentisine ayrı bir uç (`sky-club-email`) eklenir: yalnız SkyMail'in servis hesabının (`skymail-service`) token'ını kabul eder, yalnız `clubEmail`'i yazar, koşullu siler ve listeler. Yazım, e-posta sahipliğinin öbür yazımlarıyla aynı kilit altında adresin başka bir hesapta (kullanıcı adı, Primary, School, Personal ya da Club e-mail) olmadığını denetler. SkyMail istenen değeri her adres geçişiyle aynı işlemde kuyruğa yazar, yeniden dener ve her gece Keycloak'taki listeyle uzlaştırır; kaynak SkyMail'dir. core bu yazımın yolunda değildir.
5. **Girişte kullanılır.** Club e-mail, School ve Personal e-mail gibi kullanıcı adı alanına yazılabilir: parola, giriş kodu ve "Şifremi unuttum" aynı çözücüyü kullanır. Yalnız kulübün alan adındaki değer sayılır. İki hesabı gösteren giriş, bilinmeyen kullanıcı gibi reddedilir.
6. **Hesap postası oraya gitmez.** Club e-mail hiçbir zaman Primary e-mail olmaz; kulübün alan adındaki hiçbir adres Primary yapılamaz. Şifre sıfırlama bağlantısı, giriş ve Sudo kodları ve güvenlik uyarıları Primary e-mail'e gider (giriş kodunun yedeği Login code'daki gibi); doğrulama kodu yalnız doğrulanan adrese gider. Club e-mail'e hiçbir hesap postası gitmez. "Şifremi unuttum"a Club e-mail yazılırsa kişi bulunur, bağlantı Primary e-mail'e gider; ekran yazılanın bir hesaba ait olup olmadığını ve postanın gittiği adresi göstermez. Primary'si bugün kulübün alan adında olan bir hesap varsa değer silinmez; kişiden bir sonraki girişinde Primary'sini değiştirmesi zorunlu bir adım olarak istenir.
7. **Kulübün alan adı kişisel adres olamaz.** `yildizskylab.com` ve alt alan adlarındaki bir adres Personal e-mail, kendi kendine kayıt adresi ya da kişi kartından konan adres (ADR-0083 karar 7) olamaz; bu alan adına kayıt kodu gönderilmez. O adrese giden posta ortak kutuya düşer. YTÜ alan adı kuralının eşidir (ADR-0063).
8. **Bırakma.** Gece denetimi, kişi artık üye değilse (`UYELER` ağacından çıktıysa) adresi bırakır; hesap silme de bırakır. YK'dan çıkış adresi kendiliğinden bırakmaz: SkyMail YK'ya (Adresler'i yönetenlere, `skymail:manage`) "X YK'dan çıktı, kulüp adresi bırakılsın mı?" diye sorar; karar YK'nındır, yanıt gelene dek adres etkin kalır. Hesabı kapatılan (girişi kapalı) kişinin adresine dokunulmaz. Hesap silmede Club e-mail de silinir; SkyMail'in silme onayı Keycloak eşitlemesini beklemez, kimlik zaten en son silinir (ADR-0051). Club e-mail, silme komutunun taşıdığı adreslere girmez: adres kulübün kutusunundur, başka servisler veriyi onunla tutmaz.
9. **Kişiye bildirim.** Adres atanınca ve bırakılınca (hesap silme dışında) kişinin Primary e-mail'ine SkyNotify ile kısa bir bildirim gider.

**Sonuçlar:**
- Keycloak eklentisinin bir dış çağıranı daha olur (Handoff target'ın superadmin istemcisi gibi); uç ve giriş yolu aynı Keycloak yayınında çıkar.
- Kulübün alan adında bugün kişisel ya da Primary e-posta olarak duran adres varsa SkyMail onu Club e-mail olarak yazamaz (uç reddeder); açılıştan önce salt okur sayılır. Primary'si kulübün alan adında olan kişiden bir sonraki girişinde Primary'sini değiştirmesi istenir.
- Kişi başına bir etkin adres kuralı Club e-mail'i tek değerli tutar.
- ADR-0044'e, ADR-0063'e ve ADR-0083'e birer ek; CONTEXT.md'ye yeni terim Club e-mail; Club address, SkyMail, Personal e-mail, Primary e-mail, Self-registration, Erasure command, sky-account SPI ve Account center terimleri bu eke göre değişir.
- ADR-0062'ye yeni satır gerekmez: Club e-mail adres etkin oldukça hesapta durur, bırakılınca silinir; atama ve bırakmanın izi SkyMail'in denetim kaydındadır (3 yıl).

### Endüstri uygulamasıyla karşılaştırma

Karşılaştırılan: Microsoft Entra ID, Google Workspace.

**Uyanlar:**
- Microsoft Entra, doğrulanmış alan adındaki `proxyAddresses` adresleriyle girişe izin verir ve bu adresleri yönetici yönetir.
- Bir kişinin giriş adı başka birinin proxy adresiyle çakışınca Entra'da giriş bozulur; burada çakışma yazımda engellenir, girişte iki hesap çıkarsa ikisi de reddedilir.
- Parola sıfırlama kişinin kayıtlı kurtarma yoluna gider (Microsoft SSPR, Google kurtarma adresi); burada Primary e-mail'e.
- Adres kişiden düşünce onunla giriş biter.

**Sapmalar:**
1. Google Workspace takma adla girişe izin vermez; burada Microsoft'un yolu izlenir.
2. Microsoft'ta proxy adresi kişinin kendi kutusudur ve parola sıfırlama bildirimi birincil ve alternatif adrese de gider; burada adres ortak kutunun takma adıdır, hiçbir hesap postası oraya gitmez.
3. Microsoft, alternatif adresle girişte ID token'daki `preferred_username`'i o adresle doldurur; burada claim yoktur, servisler ikinci bir adres öğrenmez (ADR-0044).

**Kaynaklar:**
- Microsoft Learn, Sign-in to Microsoft Entra ID with email as an alternate login ID: https://learn.microsoft.com/en-us/entra/identity/authentication/howto-authentication-use-email-signin
- Microsoft Learn, Self-service password reset deep dive: https://learn.microsoft.com/en-us/entra/identity/authentication/concept-sspr-howitworks
- Google Workspace Admin Help, Add or delete an alternate email address (email alias): https://support.google.com/a/answer/33327
- ADR-0043 (Hesap Merkezi ve eklenti), ADR-0044 (iki e-posta), ADR-0051 (hesap silme), ADR-0063 (kayıt ve giriş kodu), ADR-0070 (bildirim), ADR-0083 (kişi kartı).

## Ek (2026-12-03): üye okuma uçları `/v1`'dedir (ADR-0101)

- YK üye listesi ve üye çözümü core'un `GET /v1/members/yk` ve `POST /v1/members/resolve` uçlarından, SkyMail'in servis hesabının `members:read` rolüyle okunur; kişinin token'ı reddedilir.

## Ek (2026-12-04): üyelik değişikliği SkyMail'e core'un olayıyla gelir

Karar (Yusuf, 2026-12-04; RabbitMQ uyum denetimi S3; ADR-0071 eki 2026-12-04). Ek 2026-12-03 k.8'in kuralları aynen geçerlidir: kulüpten çıkış adresi bırakır, YK'dan çıkış YK'ya sorulur, silme sürerken adrese dokunulmaz, hesap silme Erasure command'la bırakır. Değişen, değişikliğin SkyMail'e nasıl ulaştığıdır.

1. **Değişiklik olayla gelir.** SkyMail `skymail.core` kuyruğundan core'un `core.member.*`, `core.yk.*` ve `core.account.*` olaylarını okur. Olayın kişisinin etkin adresi yoksa olayla SkyMail'in işi yoktur. Varsa SkyMail o kişiyi core'a sorar (`POST /v1/members/resolve`) ve k.8'in kuralını yalnız ona uygular. Bu, denetimin bir kişi için yaptığının aynısıdır; olayın türüne değil core'un o anki cevabına bakılır.
2. **Denetim güvenlik ağıdır.** Saatlik denetim kalır: kaybolan ya da geciken olayı ve ilk açılıştan önceki farkları o kapatır. Denetimin kendi toplu bırakma freni değişmez.
3. **Olayla gelen bırakmalar da frenlenir.** Olay yolu da Entra'nın "accidental deletions" eşiğine uyar ve denetimin freniyle aynı pencereyi kullanır: SkyMail'in son 24 saatte kendi yaptığı bırakmalar (denetimin ve olayların) denetimin sınırını (en az 5, etkin adres sahiplerinin %10'u) geçecekse olayla bırakma yapılmaz ve uyarı verilir. O kişiler bir sonraki denetime kalır, denetim de kendi freniyle karar verir.
4. **Kuyruk ve kullanıcı.** SkyMail yalnız kendi kuyruğunu okur. Olay yayımlamaz ve kuyruk kuramaz. Tüketici elle ack verir, olay kimliğini yan etkiyle aynı işlemde kaydeder ve geçici hatada gecikmeli yeniden dener (ADR-0071 karar 6 ve sapma 5'i kapatan ek).

**Sonuçlar:**
- Kulüpten çıkan kişinin adresi, "Benim postalarım" erişimi ve hesaptaki Club e-mail'i saatler değil saniyeler içinde kalkar. YK'dan çıkış sorusu da hemen açılır.
- SkyMail'in RabbitMQ'ya ilk bağlantısıdır: ortam satırları (OpenBao referansları), `sky-lab-<ortam>-events` ağı ve rotatorda `skymail` çifti gerekir.

**Endüstri uygulamasıyla karşılaştırma.** Uyan: Microsoft Entra provisioning değişikliği artımlı döngüyle ve periyodik tam turla birlikte uygular, toplu silmeyi bir eşikle durdurur. Microsoft Graph'ın grup üyeliği bildirimi yalnız kimlik taşır, uygulama kaynağı okur. Sapma yok.

**Kaynaklar:** Microsoft Entra, how provisioning works: https://learn.microsoft.com/en-us/entra/identity/app-provisioning/how-provisioning-works · Microsoft Entra, accidental deletions: https://learn.microsoft.com/en-us/entra/identity/app-provisioning/accidental-deletions · Microsoft Graph, change notifications: https://learn.microsoft.com/en-us/graph/change-notifications-overview

## Ek (2026-12-06): kulüp adreslerini ADMIN de yönetir; posta okuma YK ve DK'da kalır

ADMIN platformun yöneticisidir, YK üyesi olmayabilir. Bir adres vermek için kendine YK rolü vermesi gerekmesin diye adres yönetimi posta okumadan ayrıldı (Yusuf, 2026-12-06).

1. **Yeni rol `skymail:addresses`.** Yalnız kulüp adreslerini yönetir: Adres ver (üye araması ve adresi olmayan YK listesi dahil), atamayı geri al, bırak, YK'dan çıkış sorusunu yanıtla, Exchange adımlarını onayla ya da yeniden gönder, ayrılanın postasını halefe ver ve geri al. Posta okumaz: "info@ / Sahipsiz", kimsenin "Benim postalarım"ı, ekip imzası ve DK'nın okuma kaydı bu rolle açılmaz. Yalnız bu rolle ayrılanın postası çağıranın kendisine verilemez (kendine vermek okumak olurdu); YK'nın devri `skymail:manage` ile eskisi gibidir.
2. **Kime.** ADMIN ve YK köklerine (ADR-0076) bir kez tohumlanır. YK'nın `skymail:use` ve `skymail:manage`'i değişmez; ADMIN'e posta okuyan rol verilmez. DK `skymail:read` ile Adresler'i yine salt okur görür; `config/dk-read-only.sh` yeni rolü yazma rolü sayar, DK almaz.
3. **Arka uç.** Adres uçları `skymail:manage` ya da `skymail:addresses` ister; okumaları ayrıca `skymail:read`. Geçiş penceresi yoktur: YK iki role de sahiptir.
4. **Pilot kapısı adres yönetimini kesmez.** Okuyucu açılırken `/v1` yalnız pilot listesine açıkken (bilet 26) listede olmayan `skymail:addresses` sahibi yalnız Adresler'i kullanır: ürün ona yalnız bu rolü söyler, kendi postasını açmaz, posta uçlarının hepsi kapalıdır. Adres yönetimi kutu kullanımı değil, yönetim işidir; servis hesaplarının uçları gibi kapının dışındadır.
5. **Denetim kaydı değişmez.** Adres ve devir işlemleri işlemi yapanın kimliğiyle yazılır; ADMIN'inki de YK'nınki gibi kaydedilir.

**Sonuçlar:**
- Adres vermek için ADMIN'e YK rolü vermek gerekmez.
- ADMIN ayrılanın postasını halefe verir, kendine veremez; posta okuma yalnız YK (`skymail:manage`) ve DK'da (`skymail:read`) kalır.

### Endüstri uygulamasıyla karşılaştırma

Karşılaştırılan: Exchange Online.

**Uyanlar:**
- Alıcıları Exchange Recipient Administrator (Recipient Management rol grubu; Mail Recipients, Mail Recipient Creation rolleri) yönetir. Kutunun içeriği ayrı yetkilerle açılır: kutuya erişim kişiye verilen Full Access iznidir, kutularda içerik araması Discovery Management'ın Mailbox Search rolüdür. `skymail:addresses` alıcı yönetimine, `skymail:manage` paylaşılan kutudaki Full Access'e karşılık gelir.
- Exchange'te alıcı yöneticisi bir kişiye başka bir kutuya Full Access verebilir (Mailbox Delegation, `Add-MailboxPermission`); burada da ayrılanın postasını halefe vermek yönetim işidir ve denetim kaydına yazılır.

**Sapmalar:**
1. **Kendine devir yok.** Exchange Recipient Administrator Full Access'i kendisine de verebilir. Burada yalnız `skymail:addresses` ile postayı kendine vermek reddedilir. Gerekçe: ADMIN'in rolü posta okumamaktır; kendine devir onu okuma rolüne çevirirdi.

**Kaynaklar:**
- Microsoft Learn, Permissions in Exchange Online: https://learn.microsoft.com/en-us/exchange/permissions-exo/permissions-exo
- Microsoft Learn, Feature permissions in Exchange Online: https://learn.microsoft.com/en-us/exchange/permissions-exo/feature-permissions
- Microsoft Learn, Manage permissions for recipients in Exchange Online: https://learn.microsoft.com/en-us/exchange/recipients-in-exchange-online/manage-permissions-for-recipients
- ADR-0076 (rol grupları), ADR-0077 (DK).
