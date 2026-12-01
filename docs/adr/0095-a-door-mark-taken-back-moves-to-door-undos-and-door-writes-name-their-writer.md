---
status: accepted
---

# Kapının geri aldığı oturum yoklaması ve alana giriş silinmez, `door_undos`'a taşınır; kapı yazımı yazanını ve kaynağını tutar; kapı görevlisi başına sayılar

Kapı geri alması (yanlış okutma, yanlış kişi) bugüne kadar `ticket_checkins` ve `venue_entries` satırını `DELETE` ile siliyordu. Bu, Deletion lifecycle'a aykırı: Check-in bir operatör işlemiyle fiziksel olarak silinmez. Ayrıca oturum yoklaması kimin yazdığını tutmuyordu (alana giriş tutuyordu), bu yüzden "hangi kapı görevlisi kaç kişi aldı" sorusu ARTLAB'den sonra yanıtlanamadı.

Karar (Yusuf, 2026-11-28: YK ve etkinlik sahipleri kapı görevlisi başına alana giriş, kapıda kayıt, oturum yoklaması, geri alınan sayıları ve ilk-son saati görsün; dışa aktarmada "Kapı görevlileri" sayfası; kapı geri alması kaydı silmesin):

1. **Geri alınan kayıt taşınır.** Geri alınan oturum yoklaması ya da alana giriş, aynı işlemde canlı tablosundan çıkar ve `door_undos`'a olduğu gibi yazılır: tür (`check_in` / `entry`), bilet, Event, oturum ya da gün, kaynak, yazan, yazıldığı an, `undone_at`, `undone_by`. Bu bir yaşam döngüsü geçişidir (geri alındı), silme değildir.
2. **Canlı tablolar yalnız geçerli olanı tutar.** Günde bir alana giriş ve oturumda bir yoklama benzersizlikleri ile sertifika kuralı, kapı, raporlar, dışa aktarmalar ve postalar gibi bütün okuyucular değişmeden kalır. Aynı bilet yeniden okutulabilir; bu yeni bir satırdır, geri alınan `door_undos`'ta kalır.
3. **Yazan ve kaynak.** Oturum yoklaması da alana giriş gibi `source` (`scan`, `desk`, `self`) ve `by_user_id` (yazan kapı görevlisi, etkin hesapsa) tutar. Eski satırlar boş kalır, tahmin yazılmaz.
4. **Kişisel veri.** `door_undos` yalnız kapı görevlilerini adlandırır; hesap silinince `by_user_id` ve `undone_by` temizlenir, satır kalır. Satır biletiyle yaşar ve geri alındıktan üç yıl sonra saklama taramasıyla silinir (Team audit kaydıyla aynı süre).
5. **Kim görür.** Event'in biletlerini okuyabilen (`ticket.read`: Privileged ve DK dahil Privileged okuyucular; her organizatör ekipte Leader, Event'i düzenleyebilen ya da `certificate:issue` rolü olan üye; Co-organizer kişi) bütün görevlilerin satırlarını görür ve "Kapı görevlileri" raporunu indirir; yalnız kapıya yazabilen kişi kendi satırını görür. Ad hesabın adıdır, e-posta gösterilmez; silinmiş hesap "Silinmiş kullanıcı" olur. Sayım kişi üzerindendir, işlem değil: core her görevli için bileti bir kez sayar (geçerli alana girişini yazdığı biletler ve yazdığı, hiçbir görevlinin geçerli girişi olmayan kapıda kayıtlar). Girişi kim yazdıysa kişi onundur; oturum yoklaması ayrı sütunda sayılır.

Neden aynı satırda `undone_at` değil: Durum sütunu iki benzersizliği kısmi indekse çevirir ve Check-in ile alana girişi okuyan her sorgunun `undone_at IS NULL` süzgecini unutmamasını ister. Bir okuyucu unutursa geri alınmış yoklama sertifikaya sayılır. Ayrı tablo bu riski sıfırlar ve önceki sürüm yeni şemada aynen çalışır.

Sektörle karşılaştırma: SQL Server'ın sistem sürümlü geçici tabloları (temporal tables) ve Microsoft Dataverse'ün denetim kayıtları da canlı satırı yalnız geçerli hâliyle tutar, eskisini ayrı bir geçmiş tablosuna yazar. Bu karar da aynı düzende. Sapma: Deletion lifecycle'ın varsayılanı aynı satırda durum tutmaktır (Archived, Revoked); kapı işaretleri için durum yerine kardeş tablo seçildi. Geri alınan kayıt normal okumalardan gizlenir, yalnız kapı görevlisi sayılarında (`undone`, `undid`) okunur. Geri getirme yoktur: yeniden okutmak yeni satır yazar.

Kapsam dışı: göç yayına girmeden önce silinen geri almalar geri gelmez; göçten önceki oturum yoklamalarının yazanı bilinmez (aynı işlemde yazılan alana girişinden çıkarılabildiği kadarı sayılır).

Uygulama: core-backend `docs/venue-entry.md` ("Who wrote it", "Taking back"), `docs/door-staff-stats.md`, göç `20261128120000_door_write_record` (#495, #496); panel Kapı sayfası "Kim kaç kişi kaydetti" (core-frontend).
