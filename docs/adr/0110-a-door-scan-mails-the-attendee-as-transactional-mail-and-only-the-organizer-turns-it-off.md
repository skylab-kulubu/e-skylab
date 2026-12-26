---
status: accepted
---

# Kapıda okutulan kişiye giden postalar işlem postasıdır: kişi kapatamaz, düzenleyen etkinlik başına kapatır; core onları kendi hızında gönderir; Wi-Fi notu yalnız hoş geldin postasındadır

Kapıda bileti okutulan ya da oturum yoklamasına katılan kişi bir haber almıyordu. Yoklamasının yazılıp yazılmadığını, sertifika için kaç oturum kaldığını, o günün programını kendisi soruyordu. Bu postalar kısa sürede çok sayıda gider: bir oturumun başında yüzlerce kişi birkaç dakika içinde yoklama verir ve hepsi aynı gönderen kutusunu kullanır. Bu yüzden türü, kimin kapatabileceği ve hızı baştan belirlenir.

## Karar

1. **Üç kapı postası vardır.**
   - **Hoş geldin:** kişinin o günkü ilk girişinde, günde bir kez. Günün programı, düzenleyenin notu ve sertifika koşulu yazar.
   - **Katılımın alındı:** her oturum yoklamasında. Kaç oturuma katıldığını ve sertifika için kaç oturum gerektiğini söyler.
   - **Günün özeti:** günün son oturumu bittikten sonra tek posta.

2. **İşlem postasıdırlar.** Kişinin kendi okutması tetikler, yalnız kendi katılımını anlatırlar. İletişim tercihine bakmaz, çıkış bağlantısı taşımaz, işlem postalarının kutusundan çıkarlar ([işlem postası ile duyuru ayrımı](0072-every-bulk-mail-honours-the-central-preference-and-skymail-keeps-a-per-stream-block-list.md)). Kişi düzeyinde kapatma ayarı yoktur.

3. **Düzenleyen her postayı etkinlik başına ayrı kapatır.** Anahtarlar varsayılan olarak açıktır, bu karardan önce açılmış etkinliklerde de. Kapatılan postanın bekleyen satırları düşer. Etkinlik kopyalanınca anahtarlar da gelir.

4. **Aynı kişiye art arda posta gitmez.** Postalar okutmadan iki dakika sonra çıkar. O sırada bekleyen yoklama bilgisi hoş geldin postasına girer; bekleyen birden çok yoklama tek postada toplanır.

5. **core kendi hızını tutar.** Kapı postaları varsayılan olarak dakikada en çok 20 tane çıkar. Gönderen kutunun dakikalık sınırı bilet, form ve hesap bilgilendirmeleri gibi öteki işlem postalarıyla ortaktır; onlara yer kalır. Bedeli: kalabalık bir oturumda yoklama postası yaklaşık 15 dakika gecikebilir.

6. **Geri alınan okutmanın postası gitmez.** Gönderimden hemen önce giriş ya da yoklama, bilet, etkinlik ve anahtar yeniden okunur; geçerli değilse posta düşer. Gitmiş posta geri alınmaz. Geri alınıp yeniden yazılan yoklama, postası gitmişse ikinci kez haber vermez.

7. **Katılımcı notu herkese açık değildir.** Düzenleyen Wi-Fi bilgisini ve salon tarifini bu nota yazar. Not hoş geldin postasında gider. core onu yalnız etkinliği düzenleyebilenin ve biletlerini okuyabilenin yanıtına koyar; hangi uygulamayla sorduğu fark etmez. Öteki herkesin yanıtında, herkese açık uçlarda ve kapı ekranında yer almaz. Etkinlik kopyalanırken yalnız istenirse ve kopyalayan notu okuyabiliyorsa gelir; panelde bu kutu işaretli açılır.

8. **Kapı düzeni seçilmezse kendiliğinden belirlenir.** Canlı oturumu olmayan etkinlikte okutma alana giriş yazar, oturumu olanda o oturuma yoklama yazar. Düzenleyen açıkça seçerse o geçerlidir; yalnız canlı oturumu olmayan etkinlik her durumda alana girişle çalışır. Okutma etkinliğin kapısından da yapılabilir, oturum seçmek gerekmez. Bu, "seçilmeyen düzen oturum bazındadır" varsayılanının ([ADR-0082](0082-the-ticket-qr-is-signed-and-static-the-ticket-page-is-a-link-and-core-renders-the-pdf.md)) yerine geçer.

9. **Alana girişin günü etkinliğin günüdür, takvim günü değil.** Gece yarısını geçen etkinlik tek gündür: 20.00'de giren kişi 01.00'de ikinci kez giriş yazdırmaz ve ikinci hoş geldin postası almaz. Etkinlik günü tanımlı değilse ve etkinlik 24 saatten uzunsa okutmanın İstanbul takvim günü geçer.

## Uygulama durumu (2026-12-26)

Üç posta da yazıldı.

- `ATTENDANCE_MAIL=on` hoş geldin ve katılım postalarını açar. Günün özeti ayrıca `ATTENDANCE_SUMMARY_MAIL=on` ister. İkisi de varsayılan olarak kapalıdır.
- Özet, günün son oturumu bittikten yarım saat sonra planlanır (`ATTENDANCE_SUMMARY_DELAY`, varsayılan `30m`). Özet açılmadan önce günü dolmuş etkinlik günleri için posta gitmez.
- Düzenleyenin özet anahtarı `attendanceSummaryMail`'dir ve varsayılan olarak açıktır.

Ayrıntılar: [kapı postaları](https://github.com/skylab-kulubu/core-backend/blob/main/docs/attendance-mail.md).

## Consequences

- **core:** üç postanın kuyruğu ve işçisi, etkinlikte üç posta anahtarı, katılımcı notu, otomatik kapı düzeni ve etkinliğin kendi kapısı. Ayrıntılar core-backend'in [kapı postaları](https://github.com/skylab-kulubu/core-backend/blob/main/docs/attendance-mail.md) ve [alana giriş](https://github.com/skylab-kulubu/core-backend/blob/main/docs/venue-entry.md) belgelerindedir. Postaların tamamı tek ayarla kapatılabilir.
- **Günün özeti** kendi anahtarını taşır ve aynı kurallara uyar.
- **SkyNotify:** her posta için zorunlu bir Bildirim türü. Üyeye e-posta ve uygulama kutusu, misafire yalnız e-posta gider.
- **Panel:** kapı düzeni, posta anahtarları ve not etkinlik düzenleyicisindedir.
- **CONTEXT.md:** Entry mode ve Venue entry güncellendi. Yeni terimler: Attendance mail, Attendee note.

## Endüstri uygulamasıyla karşılaştırma

**Uyanlar:** kişinin kendi işlemine bağlı postayı pazarlama postasından ayırmak ve ona çıkış başlığı koymamak ([toplu gönderici kuralları](https://support.google.com/a/answer/81126)); gönderimi sağlayıcının kutu başına sınırının altında tutmak ([Exchange Online sınırları](https://learn.microsoft.com/en-us/office365/servicedescriptions/exchange-online-service-description/exchange-online-limits)).

**Sapmalar:**

1. **Kişi kapatamaz.** Luma bildirim türlerini kişiye tek tek [kapattırır](https://help.luma.com/p/notification-types). Bizde postayı kapatma kararı etkinliği düzenleyendedir; kişi kapatırsa yoklamasının yazılmadığını fark etmeyebilir.
2. **Hız sınırı core'dadır, iletişim servisinde değil.** SkyNotify işlem postasını hiç bekletmez, çünkü giriş kodu da oradan gider. Kalabalık üreten taraf kendi hızını tutar.

## Considered Options

- **Kişiye "kapı postaları" tercihi.** Yeni bir tercih türü ve ekran ister; aynı bilgi için ikinci bir kapatma yeri olurdu.
- **Üyeye yalnız uygulama kutusu, misafire posta.** Posta sayısını azaltırdı ama uygulamayı kullanmayan üye haberi görmezdi.
- **Hız sınırı koymamak.** Oturum başındaki yığılma gönderen kutunun sınırına çarpar, bilet ve form postaları da gecikirdi.
- **Notu herkese açık etkinlik sayfasında göstermek.** Wi-Fi parolası etkinliğe gelmeyenlere de açılırdı.
