---
status: accepted
---

# Biletin durumu vardır, iptal edilen bilet silinmez; kontenjan dolunca kayıt bekleme listesine yazılır ve boşalan yer sıradakine kendiliğinden geçer; kişi biletini etkinlik başlayana kadar kendisi iptal eder; hatırlatma önceki akşam gider

Etkinliğin kontenjan alanı vardı ama kayıt sırasında hiçbir yol ona bakmıyordu. Bilet iptal edilemiyordu: gelemeyecek kişi yerini bırakamıyor, düzenleyen de yanlış yazılmış bileti geri alamıyordu. Dolu etkinlikte bekleyenleri düzenleyen kendi listesinde tutuyordu. Etkinlikten bir gün önce giden bir hatırlatma da yoktu.

## Karar

1. **Biletin üç durumu vardır:** `active` (etkin), `waitlisted` (bekleme listesinde), `cancelled` (iptal). Bilet iptal için silinmez, durumu değişir. Kapı, QR, PDF, sertifika, yarışma, sayılar ve etkinlik postaları yalnız etkin bileti okur. Posta kuralının istisnası, bekleme ve iptal haberleri ile düzenleyenin bekleme listesine de yazabildiği etkinlik mesajıdır. Bekleyen bilet kapıdan geçirmez. Okuyan her sorgu "iptal değil" diye değil "etkin" diye süzer; böylece bekleme listesi kendiliğinden dışarıda kalır.

2. **Kontenjanı yalnız etkin bilet doldurur.** `0` sınırsız demektir. Bileti etkin yapan her yazım, sayımı ve yazımı etkinliğin satırını kilitleyerek aynı işlemde yapar; aynı anda gelen iki kayıt son yeri birlikte alamaz. Kontenjan düşürülürse kimsenin bileti alınmaz, yeni kayıtlar bekler.

3. **Kontenjan dolunca ne olacağı kaydın yoluna bağlıdır.**

   | Yol | Bekleme listesi açık (varsayılan) | Bekleme listesi kapalı |
   | --- | --- | --- |
   | Kişinin kendi kaydı | Beklemeyi kabul ettiyse listeye yazılır | Reddedilir |
   | Formdan gelen, kabul edilmiş yanıt | Listeye yazılır | Bilet yazılmaz |
   | Biletsiz form yanıtlayanına bilet gönderme | Listeye yazılır | Bilet yazılmaz |
   | Panelden tek kişi ekleme | Kontenjan aşılarak yazılır, panel uyarır | Aynı |
   | Panelden toplu içe aktarma | Listeye yazılır; düzenleyen seçerse kontenjan aşılır | Bilet yazılmaz; düzenleyen seçerse kontenjan aşılır |
   | Kapıda kayıt | Reddedilir, listeye yazılmaz ([ADR-0093](0093-door-staff-register-a-walk-in-at-the-door-and-the-ticket-mail-goes.md)) | Reddedilir |

   Tek kişi eklemek kontenjanı aşar, çünkü konuşmacıyı ve ekibi düzenleyen böyle ekler. Forms kontenjanı bilmez; sonucu core yazar ve kişiye haberi core gönderir.

4. **Boşalan yer sıradakine kendiliğinden geçer.** Yeri boşaltan işlemin içinde, boş yer kadar en uzun bekleyen bilet etkin olur ve kişiye haber gider. Yer şu durumlarda açılır: etkin bir bilet iptal edilir, kontenjan yükselir ya da kalkar, bekleme listesi açılır, taslak yayımlanır, iptal edilmiş etkinlik geri alınır. Yalnız yayındaki ve başlamamış etkinlikte olur. Etkinlik başlayınca liste olduğu gibi kalır, silinmez. Düzenleyen bekleyen birini elle öne alabilir, gerekirse kontenjanı aşar.

5. **Kişi kendi biletini etkinlik başlayana kadar iptal eder.** Üye hesabından, misafir bilet sayfasından ([bilet sayfası girişsiz bir bağlantıdır](0082-the-ticket-qr-is-signed-and-static-the-ticket-page-is-a-link-and-core-renders-the-pdf.md)) iptal eder; sayfa önce onay sorar. Kişiye her zaman posta gider: bağlantı başkasına iletilmişse iptali böyle öğrenir, düzenleyen de bileti geri alabilir. Bekleme listesinden etkinlik bitene kadar çıkılabilir.

6. **Etkinliği düzenleyebilen herkes bilet iptal eder ve geri alır,** etkinlik bitene kadar. Gerekçe yazmak ve kişiye haber vermek isteğe bağlıdır. İptal ve geri alma ekip denetim kaydına yazılır; kayıtta gerekçe ve kişi yoktur. Geri alınan bilet yeni bağlantı ve yeni QR alır, eskileri çalışmaz.

7. **İki bilet iptal edilmez:** oturum yoklaması yazılmış bilet (önce yoklama geri alınır) ve yarışmada yarışan bilet.

8. **Formda reddedilen yanıt bileti iptal etmez, işaretler.** Ret yalnız o yanıtın yazdığı bilette görünür; panel "Forms'ta reddedildi" der ve iptal kararını düzenleyen verir. Forms "düzeltme istendi" durumunu da ret olarak bildirdiği için kendiliğinden iptal, düzeltme bekleyen kişinin biletini alırdı. Kişinin ya da düzenleyenin iptal ettiği bileti sonradan gelen bir form kabulü geri açmaz.

9. **Yeniden kaydolan kişi aynı bileti geri alır.** Yeni satır yazılmaz: iptal edilmiş bilet, kontenjan yeniden denetlenerek açılır.

10. **Hatırlatma etkinlikten önceki gün saat 18.00'de (İstanbul) gider,** o anda etkin bileti olan herkese bir kez. Kişinin kendi bileti hakkında bir işlem postasıdır: e-posta kapatılamaz, çıkış bağlantısı taşımaz. Telefon bildirimini kişi kapatabilir. Çok günlü etkinlikte yalnız ilk günden önce gider. Etkinlik başka bir güne alınırsa yeni gün için yeniden gider. Core o saatte çalışmıyorsa hatırlatmayı aynı akşam sonradan planlar; başlangıca 3 saatten az kalmışsa planlamaz. Posta "yarın" dediği için gece yarısına kadar gitmeyen hatırlatma düşer, etkinlik günü gönderilmez.

## Consequences

- **core:** biletin durumu, kontenjan denetimi, bekleme listesi, iptal ve geri alma, hatırlatma. Ayrıntılar core-backend'in [bilet iptali](https://github.com/skylab-kulubu/core-backend/blob/main/docs/ticket-cancellation.md), [kontenjan](https://github.com/skylab-kulubu/core-backend/blob/main/docs/event-capacity.md) ve [hatırlatma](https://github.com/skylab-kulubu/core-backend/blob/main/docs/event-reminder.md) belgelerindedir. İptal ve bekleme postaları ile hatırlatma ayrı ayrı açılıp kapanır.
- **SkyNotify:** bekleme listesine yazıldı, yer açıldı, bilet iptal edildi ve yarınki etkinlik için birer Bildirim türü.
- **Henüz yok:** bekleme listesi kapalı ve dolu bir etkinliğe formdan gelen kişiye "kontenjan doldu" postası gitmez; bileti olmadığı için kuyrukta karşılığı yoktur.
- **Eski mobil sürüm bozulmaz:** kendi biletlerini soran istemci, istemedikçe yalnız etkin biletleri görür; beklemeyi kabul ettiğini söylemeyen istemci dolu etkinlikte "kontenjan dolu" yanıtı alır, "kayıt oldun" sanmaz.
- **Kapı kimliği etkin bilettir.** "Bilet kapı kimliğidir" kuralı yalnız etkin bilet için geçerlidir ([ADR-0032 eki](0032-ticket-is-door-identity.md)).
- **CONTEXT.md:** Ticket'a durum eklendi. Yeni terimler: Capacity, Waitlist, Ticket cancellation, Event reminder.

## Endüstri uygulamasıyla karşılaştırma

| Ürün | Kontenjan dolunca | Yer açılınca | Kişinin iptali | Hatırlatma |
| --- | --- | --- | --- | --- |
| Luma | Bekleme listesi kendiliğinden açılır | Düzenleyen onaylar | Kişi "gelmiyorum" der | 1 gün ve 1 saat önce |
| Eventbrite | Düzenleyen açarsa bekleme listesi | Sıradakine süreli teklif | Ücretsiz bilet, etkinlik başlayana kadar | Karşılaştırılmadı |
| Meetup | Bekleme listesi | Sıradaki kendiliğinden geçer | Katılım yanıtı değiştirilir | Karşılaştırılmadı |
| Tito | Bilet başına bekleme listesi | Düzenleyen teklif gönderir | Karşılaştırılmadı | Karşılaştırılmadı |

**Uyanlar:** bekleme listesinin kendiliğinden açılması ve kontenjanı yalnız etkin kaydın doldurması (Luma); sıranın katılma zamanına göre ilerlemesi ve kendiliğinden geçiş (Meetup); ücretsiz kaydın etkinlik başlayana kadar iptali ve kişiye giden onay (Eventbrite); bir gün önceki hatırlatma (Luma).

**Sapmalar:**

1. **Yer teklif edilmez, verilir.** Eventbrite süreli teklif gönderir, Luma ve Tito düzenleyeni bekler. Etkinlikler ücretsiz ve düzenleyenin listeyi izleyecek vakti yok. Bedeli: haberi görmeyen kişinin yeri boş kalabilir; iptal edebileceği bilet sayfasının bağlantısı bu yüzden postadadır.
2. **Misafir hesapsız iptal eder.** Eventbrite hesap ister. Bizde misafirin hesabı yoktur, bilet bağlantısı zaten okuma hakkıdır.
3. **Hatırlatma tam 24 saat önce değil, önceki akşam gider.** Sabah başlayan etkinliğin hatırlatması gece gitmez.
4. **Hatırlatma e-postası kapatılamaz.** Luma kişiye kapatma ayarı verir. Bizde kişinin kendi bileti hakkında tek bir postadır. Bir saat önceki ikinci hatırlatma yoktur.

## Considered Options

- **Bekleme listesi için ayrı tablo.** Aynı kişi, aynı "bir etkinlikte bir kayıt" kuralı, aynı bağlantı ve aynı silme iki yerde tutulurdu; "hem bekliyor hem bileti var" durumu ayrıca engellenmek zorunda kalırdı.
- **İptalde bileti silmek.** Kimin, ne zaman iptal ettiği ve düzenleyenin geri alma yolu kaybolurdu.
- **Süreli teklif.** Bir kabul sayfası, süre işçisi ve iki posta daha isterdi.
- **Panelden eklemeyi de kontenjanla durdurmak.** Düzenleyen konuşmacıyı eklemek için kontenjanı değiştirmek zorunda kalırdı.
- **Form reddinin bileti iptal etmesi.** İlk uygulama böyleydi; düzeltme istenen kişinin bileti de gittiği için işarete çevrildi.

## Kaynaklar

- Luma: [bekleme listesi](https://help.luma.com/p/waitlist), [hatırlatmalar](https://help.luma.com/p/update-to-reminders-on-luma)
- Eventbrite: [bekleme listesi](https://www.eventbrite.com/features/waitlist/), [kurulumu](https://www.eventbrite.com/help/en-us/articles/811539)
- Meetup: [bekleme listesi](https://help.meetup.com/hc/en-us/articles/41229648295181)
- Tito: [bekleme listeleri](https://help.tito.io/en/articles/2003015-waiting-lists)
