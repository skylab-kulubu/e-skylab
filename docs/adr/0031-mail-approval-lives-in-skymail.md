# Mail approval lives in skymail

Event “mail users” opens skymail with an Event / Gecekodu template. Recipients are club-wide lists (all Members) and separately managed Event mail lists (GECEKODU attendees vs AGC attendees). A User without send permission confirms the values; approvers get Mail onayı in skymail and, if they approve, the send proceeds. Core does not own the approval queue. Rejected: SMTP from superadmin; 403-on-write as the product; one global list as the only audience.

## Ek (2026-12-02): News'ten doğan e-posta Mail onayına girmez (ADR-0099)

- **Mail onayı SkyNotify'da kalır.** Liste, grup, kişiler, Form yanıtlayanları ve Team mail için kural aynen.
- **News'in e-postası News onayıyla gelir.** "Yayınla ve e-postala" isteği News sürümünün parçasıdır; YK onu web ile birlikte onaylar ya da çıkarır. Sürüm CMS'e yayımlandıktan sonra core gönderimi SkyNotify'a bırakır; SkyNotify gönderir ve onu ikinci kez Mail onayına sunmaz. Gönderim kaydında onayın core'da verildiği ve onaylayan yazılır.
- **"Core does not own the approval queue" Mail onayı için aynen.** News onayı core'dadır ve bir Mail onayı değildir.

## Ek (2026-12-22): düzenleyenin etkinlik mesajı ön onaya girmez

- **Onay yerine geri alma ve sınır.** Düzenleyenin kendi etkinliğinin bilet sahiplerine ve bekleme listesine yazdığı mesaj Mail onayına girmez. 60 saniye içinde geri alınabilir, sonra gönderim sırasına girer.
- **Sınırlar.** Etkinlik başına son 24 saatte en çok 5 mesaj (geri alınan sayılmaz); etkinlik bittikten 7 gün sonra yeni mesaj yazılamaz. Alıcıyı düzenleyen seçmez: yalnız bilet sahipleri, bekleme listesi ya da ikisi.
- **Görünürlük.** Gönderme ve geri alma denetim kaydına yazılır; kayıt mesajın metnini taşımaz. YK ve DK etkinliğin bütün mesajlarını görür. DK gönderemez ve geri alamaz.
- **Gerekçe.** "Atölye 15 dakika geç başlayacak" gibi bir ileti onay bekleyemez, kitle de etkinliğe kendisi kaydolmuş kişilerdir. Luma ve Eventbrite da düzenleyenin mesajında ön onay istemez. Etkinlik posta listesine ve kulübün geri kalanına giden gönderim bugünkü gibi Mail onayından geçer.
- Mesajın akışı ve kişinin kapatabilmesi: [toplu posta kararının eki](0072-every-bulk-mail-honours-the-central-preference-and-skymail-keeps-a-per-stream-block-list.md).
