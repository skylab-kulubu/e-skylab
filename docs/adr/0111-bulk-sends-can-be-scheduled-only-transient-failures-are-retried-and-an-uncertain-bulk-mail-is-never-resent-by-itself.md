---
status: accepted
---

# Toplu gönderim ileri tarihe zamanlanabilir ve kitlesi saatinde çözülür; yalnız geçici hata yeniden denenir, sonucu belirsiz toplu posta kendiliğinden yeniden gönderilmez; motor ölçüleri yalnız toplamdır

SkyNotify toplu postayı öncelik şeridi, dakikalık ve günlük bütçe, sağlayıcı kısmasına uyma ve duraklat, sürdür, iptal işlemleriyle gönderiyor. Dört konu açıktı:

- **Zamanlama yok.** Gönderim kurulduğu anda başlıyor. Sabah gidecek posta için birinin sabah ekran başında olması gerekiyor.
- **Başarısız satırın çaresi yok.** Beş otomatik denemeden sonra düşen alıcı, sebebi geçici olsa da bir daha denenmiyordu. Hangi satırın yeniden denenmeye değdiği de görünmüyordu.
- **İki kez gidebilen posta.** Gönderimine başlanmış, ama sonucu yazılamadan süreci kapanmış toplu satır sessizce kuyruğa dönüyor ve aynı kişiye ikinci kez gidebiliyordu.
- **Motorun hâli eksik görünüyor.** Panelin özeti kuyruktaki satır sayısını ve kısmanın sürüp sürmediğini gösteriyor; bütçenin ne kadarının kullanıldığını, hangi şeridin beklediğini ve en eski bekleyenin yaşını göstermiyor.

## Karar

1. **Toplu gönderim ileri tarihe kurulabilir.** En erken 10 dakika, en geç 30 gün sonrasına. Liste, grup, haber, onaylı gönderim ve ekip postası aynı kurala uyar.
   - **İçerik kurulduğu anda sabitlenir:** şablonun sürümü ve haberin o anki kopyası.
   - **Kitle saatinde çözülür.** Arada üye olan alır; tercihini kapatan, adresi bastırılan ya da haberi görme hakkını yitiren almaz.
   - **Başlamadan önce iptal edilebilir.** Saat ve içerik, başlamasına 2 dakikadan fazla varken düzenlenebilir; onaylı gönderimin saatini yalnız onaycı değiştirir (madde 4). Kitle değişikliği iptal ve yeni gönderimdir.
2. **Zamanlanmış gönderim kendiliğinden geç gitmez.** Başlatma tek işlemdir: ya bütün satırlar yazılır ya hiçbiri. Gereken bir servis yanıt vermezse en çok 2 saat yeniden denenir. Sonra gönderim "başlatılamadı" olur ve gönderene söylenir. Kaynak kayıt arşivlenmişse ya da gönderenin gönderme yetkisi kalkmışsa başlamaz.
3. **Doğrudan zamanlanan haber kurulduğu hâliyle gider.** Kayıt sonradan değişirse panel "kayıt değişti" der; gönderen isterse yeni sürümü alır. Haberin yayın saati ve yayınla birlikte istenen postası bu kuralın dışındadır: ikisi de core'daki haber onayının parçasıdır ([haber core'da yazılır ve onaylanır](0099-news-is-written-and-approved-in-core-and-core-alone-publishes-it-to-inscribed.md)) ve SkyNotify'da ayrıca Mail onayına sunulmaz.
4. **Mail onayından geçen zamanlanmış gönderimde yalnız onaylanan içerik gider.** Saatini yalnız onaycı değiştirir; saat değişikliği onayı düşürmez. İçerik onaydan sonra değişirse onay düşer, istek yeniden onaya gider ve onaycıya "değişti" postası gider. Onaycının kendi düzenlemesi onayın parçasıdır, onayı düşürmez. Saat yeniden onaylanmadan gelirse gönderim gitmez, sunana haber verilir.
5. **Her başarısız satırın bir sınıfı vardır ve yalnız geçici hata yeniden denenir.** Sınıflar: geçici, kalıcı ret, bastırılmış adres, tercih ya da çıkış, ayrılmış alan adı, şablonun kişi için üretilememesi, iptal, belirsiz.
   - "Başarısızları yeniden dene" yalnız geçici sınıfı kuyruğa döndürür: satır başına en çok 3 kez, gönderim kuyruğa girdikten sonraki 7 gün içinde.
   - Kalıcı ret, bastırma, tercih ve çıkış hiçbir yoldan yeniden denenmez.
   - Dönen satır tercih, izin ve çıkış denetimlerinden yeniden geçer; arada bastırılmış adres dönmez.
6. **Sonucu belirsiz toplu posta kendiliğinden yeniden gönderilmez.** Gönderimine başlanmış ama sonucu yazılamamış satır "belirsiz" olur ve raporda görünür. Elle yeniden gönderilebilir; bunu yalnız Mail onayı onaycısı (`skynotify:mails:approve`) "iki kez gidebilir" uyarısıyla yapar. Sistem postası (giriş kodu, bildirim) bugünkü gibi kendiliğinden yeniden denenir: kod bekleyen kişi için eksik posta, çift postadan kötüdür.
7. **Kim neyi yönetir.** Yeni rol yoktur.

   | İş | Kim |
   |---|---|
   | Haberi doğrudan gönderme ve zamanlama; her gönderimi duraklatma, sürdürme, iptal | `skynotify:mails:write` ve `skynotify:mails:send` birlikte (YK ve ADMIN); servis hesabı yapamaz |
   | Kendi gönderimini yönetme | göndereni, `skynotify:mails:write` ile |
   | Her gönderimin geçici hatalarını yeniden deneme | doğrudan gönderebilen ya da `skynotify:mails:approve` |
   | Belirsiz satırı yeniden gönderme | yalnız `skynotify:mails:approve` |

8. **Motor ölçüleri yalnız toplamdır.** Panel `skynotify:mails:read` sahibine şerit başına bekleyeni, en eski bekleyenin yaşını, bütçeyi, kısmayı, duraklamış gönderimleri ve belirsiz satırları gösterir. Aynı ölçüler Prometheus biçiminde `GET /v1/metrics`'tedir ve dışarıdan 404 alır. Hiçbir ölçü kişiyi, adresi, konuyu, şablonu ya da gönderimi adlandırmaz.

## Uygulama durumu (2026-12-26)

Kararın bütün maddelerinin kodu SkyNotify'ın iki deposunun `main` dalındadır.

- **Ayarsız çalışır:** bir listeye, gruba ya da tek kişiye doğrudan gönderimi zamanlamak, düzenlemek ve iptal etmek.
- **Ayar ister:** haberi zamanlamak ve Mail onayına sunulan gönderime (ekip postası dahil) saat vermek. `SKYNOTIFY_NEWS_APPROVAL_SCHEDULE=on` gerekir; varsayılanı `off`'tur. Kapalıyken yeni saat isteği `409 schedule.not_supported` alır ve panel bu iki yerde saat seçtirmez. Önceden kurulmuş gönderim yine saatinde gider ve iptal edilebilir.
- **Zamanlanamaz:** form yanıtlayanlarına gönderim (onaya sunulanı da), servis hesabının postası ve core'da onaylanan haberin postası.
- **Yeniden deneme ve belirsiz satır (5–7):** hata sınıfları, elle yeniden deneme ve yetkileri yazıldı.
- **Motor ölçüleri (8):** panelin özetinde ve `GET /v1/metrics`'te. Uç yalnız kabın içinden yanıt verir, dışarıdan 404 alır.

Ayrıntılar skynotify-backend'de: [zamanlanmış gönderim](https://github.com/skylab-kulubu/skynotify-backend/blob/main/docs/zamanlanmis-gonderim.md), [teslim hataları](https://github.com/skylab-kulubu/skynotify-backend/blob/main/docs/delivery-failures.md), [gönderim motoru](https://github.com/skylab-kulubu/skynotify-backend/blob/main/docs/gonderim-motoru.md).

## Consequences

- **SkyNotify.** Zamanlama alanları ve saati gelen gönderimi başlatan döngü; onaylı zamanlanmış gönderimin "yeniden onay bekliyor" durumu; motor olaylarının kişisiz kaydı. İçerik silme ve maskeleme işleri başlamamış gönderimi atlar.
- **SkyNotify paneli.** "Zamanla", hata sınıflarına göre rapor, "Başarısızları yeniden dene" ve gönderim motoru kartı. Saat Türkiye saatiyle gösterilir.
- **Rapor.** Yeni sayılar da toplamdır; alıcıyı kişi kişi kimin gördüğü değişmez ([açılma ve tıklama kaydı kararı](0074-skymail-records-opens-and-clicks-per-person-and-members-object-in-account-center.md)).
- **Haber ve duyuru kararı** bu karara bir ekle bağlanır: [doğrudan gönderen ve zamanlama](0067-news-and-announcements-are-mailed-through-skymail-and-core-picks-the-audience.md).
- **CONTEXT.md.** "Scheduled send" eklenir; "Mail onayı", "News send" ve "Delivery" güncellenir.

## Endüstri uygulamasıyla karşılaştırma

**Uyanlar**

- Zamanlama, saatinden önce durdurma ve kitlenin gönderim anındaki hâliyle alınması (Mailchimp'te kural tabanlı segment gönderime kadar güncel kalır).
- Kalıcı ret ile geçici hatanın ayrılması ve kalıcı reddin yeniden denenmemesi (RFC 5321; Mailchimp'in "hard bounce" ve "soft bounce" ayrımı).
- Moderasyonda onay, gerekçeli ret ve süresi dolan istek (Exchange Online).
- Ölçülerin Prometheus metin biçiminde, dışarıya kapalı bir uçtan okunması.

**Sapmalar**

1. Zamanlanmış gönderim durdurulmadan düzenlenebilir; sınır 2 dakikadır. Mailchimp düzenlemeden önce, en az 5 dakika kala durdurmayı ister.
2. Onaycı içeriği düzenleyebilir; her düzenleme kaydedilir ve sunana söylenir. Exchange moderatörü yalnız onaylar ya da reddeder.
3. Toplu şeritte belirsiz sonuçta "en az bir kez" yerine "en çok bir kez" seçilir: yüzlerce kişiye ikinci kopya, birkaç eksikten kötüdür. SMTP'nin olağan davranışı yeniden denemektir.

## Considered Options

- **Kitleyi kurulduğu anda dondurmak:** tercihini sonradan kapatan kişiye de gider. Reddedildi.
- **Haberi saatindeki hâliyle göndermek:** gönderenin görmediği metin gider. Reddedildi.
- **Onaylı gönderimi içerik değişse de eski onayla göndermek:** okur onaylanmamış ya da eskimiş metni alır. Reddedildi.
- **Başarısızları belli aralıklarla kendiliğinden yeniden denemek:** beş otomatik deneme zaten var; ötesi gönderenin kararıdır.
- **Geç kalan gönderimi servis gelince kaç saat sonra olursa olsun göndermek:** sabah 10 postası gece gider. Reddedildi.
- **Belirsiz satırı hiç yeniden göndermemek:** eksik kaldığı bilinen kişi için çare kalmaz.

## Kaynaklar

- [Mailchimp: Schedule or pause a regular email campaign](https://mailchimp.com/help/schedule-or-pause-a-regular-email-campaign/)
- [Mailchimp: Soft vs. hard bounces](https://mailchimp.com/help/soft-vs-hard-bounces/)
- [Exchange Online: Manage message approval](https://learn.microsoft.com/en-us/exchange/security-and-compliance/mail-flow-rules/manage-message-approval)
- [RFC 5321: Simple Mail Transfer Protocol](https://www.rfc-editor.org/rfc/rfc5321)
