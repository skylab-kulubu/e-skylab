---
status: accepted
---

# SkyMail ayrı bir üründür; YK üyesinin kulüp adresi info@'nun takma adıdır, kişi yalnız kendi adresinin postasını görür, info@ ve sahipsiz postayı bütün YK yönetir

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
- **Uygulama durumu:** yazılmadı; kiracı denemesi yapıldı.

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
