---
status: accepted
---

# Ekip çalışma alanı: ekip toplantısı, yoklama, görev, oylama, öğrenme ve raporlar core'da, Event'ten ayrı varlıklardır; her ekip kullanır, YK kulüp genelini tek panodan görür

Ekiplerin iç işleri (haftalık toplantı, yoklama, ödev ve teslim, alt ekipler, fikir oylaması, müfredat, ders notları, toplantı tutanağı) bugün platformun dışında yürüyor. Bir ekip bunun için kendi sitesini ve kendi kullanıcı tabanını yazdı; öbür ekipler ya hiç tutmuyor ya da tablo kullanıyor. Kulüp yönetimi ekiplerin ne kadar çalıştığını, kaç kişinin geldiğini, ödevlerin teslim edilip edilmediğini göremiyor.

Platformda kimlik, ekip ağacı ve liderlik (ADR-0065), dönem (Season), dosya (Media), bildirim (ADR-0070) ve denetim kaydı zaten var. Etkinlik yoklaması da var (Event, Oturum, Check-in), ama o kulübün dışa dönük etkinliği içindir: bilet, kapı, sertifika, misafir ve herkese açık sayfa taşır.

Karar (2026-12-01: arkadaki ekip yönetimi özelliklerinin hepsi platformun kendi kodunda olsun, bütün ekipler kullanabilsin, sektörde örnekleri olan bir ürün olsun, YK bütün ekipleri tek yerden görüp yönetebilsin; aynı gün: ekip toplantısı mevcut Event/Oturum/bilet/kapı yapısını kullanmaz; açık soruların altısı önerildiği gibi kararlaştırıldı):

1. **Ekip çalışma alanı (Team workspace) her Team'in iç çalışma yeridir.** Çalışma alanı bir Team'e (ADR-0065'teki ekip; alanın hemen altındaki ekip) aittir ve o Team'in Keycloak grup kimliğiyle anılır, Team code'la değil: kod değişse ya da ekip taşınsa kayıtlar bağlı kalır, kod değiştirme denetimi bu kayıtları saymaz. Alt ekipler (squad) yeni bir varlık değildir: çalışma alanındaki her kaydın bir **kapsamı** vardır, ya bütün Team ya da seçilen alt ekipler. Alt ekibin Leader'ı (`LIDERLER` / `KOORDINATORLER`) kendi alt ağacındaki kapsamı yönetir.

2. **Ekip toplantısı (Team meeting) Event değildir.** Ayrı varlıklardır: toplantı serisi, ekip toplantısı, toplantı yoklaması, mazeret bildirimi, tutanak. Event, EventDay, Oturum, Ticket, Check-in, Venue entry, kapı ve sertifika tablolarına bağlanmaz; ekip toplantısı hiçbir herkese açık yüzeyde, sitede, takvimde ya da kapıda görünmez, bilet yazmaz, sertifika kuralına sayılmaz. Ortak altyapı kullanılır: kullanıcı ve ekip ağacı, Season, Media, bildirim servisi, saklama taraması, hesap silme.

3. **Toplantı serisi ve toplantı.** Seri haftalıktır (gün, saat, süre, yer ya da çevrim içi bağlantı, kapsam), bitişi verilmezse etkin Season'ın sonudur; saat dilimi Europe/Istanbul. Seriden doğan toplantılar ileriye dönük açılır; tek bir tarih iptal edilir ya da ertelenir, seri değişikliği yalnız gelecek toplantılara geçer. Tek seferlik toplantı da açılabilir. Toplantı, başladığı tarihi kapsayan Season'a bağlanır.

4. **Yoklama dört durumludur: Var, Geç, Mazeretli, Yok.** Devam oranı = (Var + Geç) / (Var + Geç + Yok); Mazeretli paydadan çıkar, Geç ayrıca sayılır. Durumlara ağırlık verilmez.
   - **Kendi yoklamasını alma:** toplantı ekranında 6 haneli, 30 saniyede bir değişen **yoklama kodu** ve aynı kodu taşıyan QR durur; önceki kod 30 saniye daha geçer. Kod sunucuda saklanmaz, toplantının sırrından ve zamandan türetilir. Yoklama toplantıdan 15 dakika önce açılır, Leader kapatana ya da bitişten 2 saat sonrasına dek açık kalır. Kodu yalnız toplantının kapsamındaki o anki üye girebilir; kişi başına yanlış deneme sınırlıdır. Başlangıçtan ekip ayarındaki süre (varsayılan 10 dakika) sonra giren Geç sayılır.
   - **Elle işaretleme:** toplantıyı yöneten her satırı değiştirebilir; her değişiklik yazanıyla, eski ve yeni değeriyle saklanır.
   - **Kapanış:** kapanışta beklenen kişiler (o anki kapsam üyeleri, Leader grupları dahil) dondurulur; işaretsiz olan Yok olur, önceden mazeret bildiren Mazeretli olur (ekip ayarıyla Leader bunu kapatabilir). Sonradan ekibe katılan geçmiş toplantıda beklenmez, ayrılanın satırı kalır.
   - **Mazeret bildirimi:** üye toplantıdan önce "Katılamayacağım" der, isteğe bağlı kısa bir not yazar. Mazeretin nedeni ayrı bir alan olarak tutulmaz. Durumun adı "Mazeretli"dir.
   - Süre ölçülmez (giriş/çıkış yok).

5. **Görev (Team task) her atanana ayrı işler.** Görevin kapsamı Team, alt ekipler ya da kişilerdir; yayımlanınca kapsamdaki her kişi için bir **görev ataması** açılır ve son tarihten önce kapsama katılan kişi de eklenir. Kapsamdaki Leader grupları görevde varsayılan olarak yoktur; görev isterse onları da kapsar. Kapsamdan çıkan kişinin ataması kalır ama yeni teslim yapamaz. Durum kişi başınadır: Atandı, Teslim edildi, Düzeltme istendi, Kabul edildi, Muaf. **Geç** ve **Eksik** saklanmaz, (kişiye verilmiş ek süre dahil) son tarihten hesaplanır. Bir kişinin tamamlaması başkasını tamamlamaz.
   - Teslim türü görevde seçilir: dosya, bağlantı, kısa metin ya da yalnız "Tamamladım". Yeniden teslim yeni bir sürümdür, eskisi silinmez.
   - İsteğe bağlı **teslim kapanışı**: yoksa geç teslim serbesttir ve Geç işaretlenir; varsa kapanıştan sonra teslim edilemez. Puan kesintisi yoktur.
   - **Ek süre** kişi başınadır; "teslim etmeyenlere ek süre" toplu verilir, kopya görev açılmaz.
   - **Değerlendirme:** Kabul ya da Düzeltme iste, yorumla; puan isteğe bağlıdır. Değerlendiren, görevin kapsamını yöneten kişidir.
   - Teslim dosyası kendi Media purpose'ıyla özeldir: şifreli, virüs taramalı, kalıcı adresi yoktur; core her açılışta kısa ömürlü bağlantı verir ve açılışı kaydeder. Görevi göremeyen dosyayı da göremez.

6. **Fikir oylaması.** Pano üzerinde fikirler (üyeler ekleyebilir; Leader bunu kapatabilir), her fikre Destek, Nötr ya da Karşı; oy açıkken değişir. Sıralama ağırlıklıdır (varsayılan 10 / 2 / −5, pano başına değişir) ve sayılar her zaman yanında görünür. Sonuçlar canlı ya da kapanışta açılır. **Oylar gizlidir:** kim ne oy verdi kimseye gösterilmez, Leader ve yöneten dahil; kişi yalnız kendi oyunu görür; sayılar ve sıralama açıktır. Kapanışta karar metni yazılır, seçilen fikir göreve dönüştürülebilir. Tek ya da çoklu seçimli anket aynı varlığın türüdür.

7. **Öğrenme yolu ve kaynaklar.** Öğrenme yolu kurs ve modüllerden oluşur; modül ya kişinin "Tamamladım" demesiyle ya da bağlı görevi kabul edilince tamamlanır. Ön koşul ve sıralı kilit yoktur. Kaynak bir bağlantı, ekip içi özel bir dosya ya da kısa bir nottur; modüle bağlanabilir.

8. **Tutanak ve ekip notu.** Toplantının tutanağı gündem, notlar, kararlar ve aksiyon maddelerinden oluşur; katılımcılar yoklamadan gelir; yayımlanınca kapsam üyeleri okur. Aksiyon maddesi tek adımda göreve dönüşür. PDF sunucuda üretilmez, tarayıcıdan yazdırılır. **Ekip notu** çalışma alanında görünen, onaysız, sabitlenebilir kısa bir duyurudur; altında yorum yoktur. E-postayla gitmesi gereken duyuru mevcut Team mail'dir (ADR-0067 eki, YK onaylı); ekip notu News (ADR-0067) değildir ve dışarıda görünmez.

9. **Ekip durumu ve uyarılar.** Leader iki haftada bir **ekip durumu** yazar: Yolunda, Riskli ya da Yolunda değil, kısa bir notla; yazılmazsa "güncelleme yok" görünür ve Leader'a hatırlatma gider. Ayrıca core açık kurallı **uyarılar** hesaplar: 21 gündür toplantı yok; son 4 haftanın devam oranı %60'ın altında ya da önceki 4 haftaya göre 15 puan düştü; zamanında teslim %50'nin altında; Leader yok ya da Leader'ın Membership term'i doldu; ekip durumu 30 gündür yazılmadı. Tek bir bileşik "sağlık puanı" hesaplanmaz; her uyarı nedeniyle görünür.

10. **Aktif üye:** o an Team'de olan ve son 28 günde en az bir toplantıda Var/Geç olmuş, bir görev teslim etmiş, oy vermiş ya da bir modül tamamlamış kişi.

11. **Yetki.** Çalışma alanı kararları core'un tek bir yardımcısından geçer ve kişinin token'ındaki yola değil, core'un okuduğu güncel Keycloak üyeliğine bakar (ADR-0065).
    - **Okuma:** kaydın kapsamındaki üyeler; kapsamı yöneten Leader'lar (atalar dahil, ADR-0065 karar 2); Privileged okuyucular (DK ve `global:read`, ADR-0077).
    - **Yönetme** (oluşturma, düzenleme, yoklama işaretleme, değerlendirme, kapatma, arşivleme): kapsamın Team manager'ı ve Privileged yazıcılar (ADMIN, YK). Rol kipinde Privileged yazma yeni `workspace:manage` rolünden gelir (ADMIN ve YK köklerine eşlenir); DK'ya hiçbir yazma rolü verilmez.
    - **Kendi işleri** (yoklama kodu, mazeret, teslim, oy, modül tamamlama): yalnız kişinin kendisi ve yalnız kapsamdaysa. DK üyesi bir ekipte üyeyse orada kendi işini yapar.
    - **Kişi verisi:** üye yalnız kendi yoklamasını, teslimini ve ilerlemesini görür; başka üyelerinkini görmez, sıralama tablosu yoktur. Kapsamı yöneten kendi kapsamındaki herkesinkini görür.
    - Alan düzeyindeki liderliklere (ör. bir alanın `LIDERLER` grubu) bu ADR yeni hak vermez; alan görünümü kulüp panosunun süzgecidir.
    - Bir Leader'ın yazdığı ekip ayarı (ADR-0065 eki 2026-10-25) yalnız daraltır: üyelerin fikir ve kaynak eklemesini kapatmak, mazeret bildiriminin kendiliğinden Mazeretli sayılmasını kapatmak, kullanılmayan bölümü gizlemek.

12. **Kulüp geneli pano.** ADMIN, YK ve DK bütün Team'leri tek sayfada görür: Team başına üye ve aktif üye, dönemdeki toplantı sayısı, devam oranı ve eğilimi, zamanında teslim oranı, son toplantı, ekip durumu ve uyarılar; karşılaştırma ve eğilim grafikleri, Team × hafta devam ısı haritası, alan ve Season süzgeci, CSV. Panodan bir Team'in çalışma alanına, oradan üyeye inilir. YK ve ADMIN indikleri her Team'i yönetir (Privileged), DK yalnız okur. **Leader'lar** kendi Team'lerinin raporunu görür ve kendi Team'ini yalnız **adsız kulüp ortalamasıyla** kıyaslar; başka Team'lerin adını ve sayılarını görmez. Team adlı karşılaştırmayı yalnız YK, DK ve ADMIN görür.

13. **Yer.** Çalışma alanı Panel'dedir ve yalnız Leader'lara değil Team'in bütün üyelerine açılır. Üyenin menüsü **"İşlerim"** ve **"Ekibim"**dir, başlığı "SKY LAB · Ekibim"; üyenin Panel'deki ilk sayfası "İşlerim"dir (bugünkü toplantı ve yoklama kodu alanı, açık görevler, açık oylamalar, notlar). Ayrı bir ürün ya da alan adı açılmaz. Kulüp panosu "Kulüp yönetimi" bölümündedir. Ekranların maketleri uygulanmadan önce Panel'in tasarım sahibine gösterilir. sky-app için core uç noktaları sözleşme olarak verilir; uygulamayı Mobile Lab yazar.

14. **Bildirimler.** Core bildirim servisine ne olduğunu ve kime gideceğini söyler (ADR-0070): görev atandı, son tarih yaklaşıyor, düzeltme istendi, değerlendirildi, toplantı hatırlatması, tutanak yayımlandı, oylama açıldı ve kapanıyor, ekip notu, Leader'a haftalık özet ve durum hatırlatması. Hepsi isteğe bağlıdır ve Communication preference'ta ekip başına yeni bir **Ekip çalışması** türüne bağlanır (Team'in üyesine varsayılan açık); kutu öğesi tercihten bağımsız yazılır.

15. **Silme ve saklama.** Toplantı, görev, oylama, kurs ve kaynak silinmez, arşivlenir (Deletion lifecycle). Yoklama satırı yaşarken silinmez, yalnız durumu değişir. Süreler (ADR-0062'nin tablosuna bu ADR'nin ekiyle girer):
    - Kişi başına yoklama, görev ataması durumu ve öğrenme ilerlemesi, kaydın Season'ından sonraki iki Season da bitince kişisiz sayıya döner (sayılar ve oranlar kalır, kişi bağı gider).
    - Teslim dosyaları, görevin Season'ının bitişinden 1 yıl sonra silinir; teslimin kaydı (sürüm, zaman, durum) kalır.
    - Mazeret notu toplantıdan 30 gün sonra silinir.
    - Kişi başına oylar kapanıştan 30 gün sonra silinir, sayılar kalır.
    - Yoklama değişiklik geçmişi değişiklikten 1 yıl sonra silinir.
    - Yanlış yoklama kodu denemeleri denemeden 1 saat sonra silinir (çalışma alanı işi); çalışma alanı kapalı olsa da en geç 1 gün sonra (saklama kuralı).
    - Season'ı olmayan kayıtta süre kaydın tarihinden sayılır.
    - Hesap silmede kişinin teslim dosyaları, notları, yorumları ve oyları silinir; yoklama ve görev durumları kişisiz sayıya dönüşür; yazar alanları Silinmiş kullanıcı olur.

16. **Geçmişin aktarılması.** Kendi iç panelini yazan ekibin (AIR LAB) 2025-2026 geçmişi, daveti kabul edip e-postası eşleşen hesaplara aktarılır: yoklama, görev durumları, müfredat ilerlemesi ve ders notları. Teslim dosyaları ve kişi başına oylar aktarılmaz; dosyalar ekibin Leader'larına arşiv olarak verilir. Eşleşmeyen kişinin satırı aktarılmaz. Aktarım bittikten sonra ekibin iç paneli kapanır.

17. **Açılış.** `TEAM_WORKSPACE` anahtarı `off` (varsayılan), `pilot` (yalnız adı verilen Team'ler) ya da `on`. Çalışma alanı Team manager'a dayandığı için `TEAM_DELEGATION` açıkken çalışır. Sıra: önce sandbox, sonra production'da yalnız AIR LAB ile 2–3 haftalık pilot, sonra bütün Team'ler. Açılışta Leader'lara kısa bir kılavuz postası gider. _Güncelleme (2026-12-31): pilot yapılmadı, çalışma alanı doğrudan bütün Team'lere açıldı._

## Consequences

- Core'a yeni tablolar, iki Media purpose (ekip teslimi ve ekip kaynağı), yeni bir yetki kaynağı türü ve `workspace:manage` rolü gelir; Panel'de "Ekibim" bütün üyelere açılır ve "İşlerim" eklenir; bildirim servisine yeni bildirim türleri, Communication preference'a yeni tür gelir.
- Etkinlik tarafında hiçbir şey değişmez: Event, Check-in ve kapı okuyucularına "iç toplantı değilse" süzgeci girmez.
- Ekiplerin kendi yazdığı iç paneller gereksizleşir; ilki karar 16 ile aktarılıp kapanır.
- Kulüp panosu anlamlı veri için ekiplerin birkaç hafta kullanmasını ister; bu yüzden ilk yayında toplantı, yoklama ve görev gelir, pano ve raporlar ikinci yayında.
- ADR-0062'nin tablosuna karar 15'in satırları eklenir.
- Sözlüğe yeni terimler girer: Team workspace, Team meeting, Meeting series, Attendance status, Attendance code, Absence notice, Attendance rate, Meeting minutes, Team task, Task assignment, Task submission, Idea board, Learning path, Team notice, Team status update, Risk signal, Active member, Club overview.
- "Duyuru" sözcüğü News ve Team mail için kalır; çalışma alanındaki onaysız ileti "ekip notu"dur.

## Endüstri uygulamasıyla karşılaştırma

Aynı olanlar: Moodle Attendance'ın dört yoklama durumu ve dönen kodla öğrencinin kendi yoklamasını alması; Google Classroom ve Teams for Education'ın kişi başına teslim, iade (düzeltme isteme) ve son tarihten hesaplanan geç/eksik durumu; Canvas ve Moodle'ın kişi başına ek süresi; Loomio'nun açıkken değişen oyu ve kapanışta yazılan karar metni; Linear ve Asana'nın üç durumlu proje güncellemesi ve hatırlatması; Teams Class Insights'ın gerekçesi görünen uyarı kartları ve kurumdan sınıfa, sınıftan öğrenciye inişi; öğrenci kulübü platformlarının (CampusGroups, Anthology Engage) kulüp başına katılım raporu.

Sapmalar: yoklama durumlarına ağırlık verilmez (Moodle verir); önceden mazeret bildirimi eklendi; üyeye düşük devam için otomatik posta gitmez; süre ölçülmez; Planner'daki gibi paylaşılan tek görev durumu yoktur; puan kesintisi ve rubrik yoktur; kanban ve döngü yoktur; oylarda "engel" (Loomio) yoktur; oylar gizlidir ve sıralama ağırlıklıdır; modül ön koşulu (Canvas) yoktur; aksiyon maddesi doğrudan göreve bağlanır; ekip notunda yorum yoktur; bileşik sağlık puanı yoktur; iç toplantı etkinlik yoklamasından ayrıdır (öğrenci kulübü platformları ikisini aynı etkinlik kaydında tutar).

## Considered Options

- **Ekip toplantısını ekip içi Event/Oturum olarak tutmak** (listelenmeyen Event, kapsamdaki üyeler kendiliğinden katılımcı, Check-in'e Mazeretli durumu): yoklama, QR ve dışa aktarma hazırdı. Seçilmedi: Event dışa dönük etkinliktir; bilet, kapı, sertifika, taslak/yayın, herkese açık okuma ve misafir kuralları iç toplantıda anlamsız, her Event sorgusuna "iç toplantı değilse" süzgeci girer, Check-in'in tek durumlu defteri (ADR-0095) bozulur.
- **Görevi Forms'ta "her görev bir form" olarak yürütmek:** hızlı ama kişi başına durum, gecikme, ek süre, değerlendirme ve rapor yok; Forms başka bir ekibin ürünü ve kendi yetki kuralı var.
- **Ayrı bir ürün ve alan adı** (yeni depo, yeni oturum, yeni Keycloak istemcisi): üye için daha temiz bir kapı, ama aynı yetki, aynı tasarım dili ve aynı ekip sayfaları ikinci kez yazılır. Panel'in kabuğu Forms düzenine geçtiği için (üstte herkesin işi, altta Kulüp yönetimi) üye bölümü oraya oturur; core uç noktaları ürün bağımsız olduğu için ileride ayrılmak core'u değiştirmez.
- **Planner gibi paylaşılan tek durum:** bir kişi tamamlayınca herkes için tamam. Seçilmedi: Leader'lar "kim yaptı" diye bakıyor, ödev kişi başınadır.
- **Bileşik sağlık puanı:** tek sayı karşılaştırmayı kolaylaştırır ama nedenini saklar ve ağırlıkları tartışmaya açar. Yerine açık kurallı uyarılar ve Leader'ın kendi durumu.
- **Açık oylama** (kim ne verdi görünür): öğrenci ekibinde baskı yaratır; gizli oy ve açık sayılar.
- **Leader'ların adlı kulüp karşılaştırması:** ekipler arası sıralamayı Leader'lara açar ve yarışa çevirir; Leader yalnız adsız ortalamayı görür.
- **Toplantı süresini ölçmek** (giriş/çıkış): kapıda çıkış yok, etkinlik yoklamasıyla aynı ilke.

## Kaynaklar

- Kararlar (2026-12-01): ekip yönetiminin platformda, bütün ekipler için, sektör örnekli ve YK'nın tek yerden gördüğü bir ürün olması; ekip toplantısının Event yapısını kullanmaması; altı açık sorunun önerildiği gibi kapanması: üyeler Panel'e girer ("İşlerim" + "Ekibim"), AIR LAB geçmişinin eşleşen hesaplara aktarılması (dosyalar ve oylar hariç), saklama süreleri, Leader'ın yalnız adsız ortalamayla kıyaslaması, gizli oy, sandbox → AIR LAB pilotu → bütün ekipler.
- Moodle, Attendance: https://docs.moodle.org/502/en/Attendance
- Instructure, Canvas Submissions API: https://developerdocs.instructure.com/services/canvas/resources/submissions
- Instructure, How do I add requirements to a module: https://community.instructure.com/en/instructure/kb/articles/660897-how-do-i-add-requirements-to-a-module
- Google, Classroom Help: https://support.google.com/edu/classroom/answer/6020284 ; https://support.google.com/edu/classroom/answer/9335069
- Microsoft, Grade, return, and reassign assignments: https://support.microsoft.com/en-us/education/grade-return-and-reassign-assignments
- Microsoft, Insights in Microsoft Teams for Education: https://learn.microsoft.com/en-us/microsoftteams/class-insights
- Microsoft, Assign people to tasks in Planner: https://support.microsoft.com/en-us/office/assign-people-to-tasks-3a1b23f0-4dce-43a2-ae0f-b4c7bc1164b4
- Linear, Initiative and project updates: https://linear.app/docs/initiative-and-project-updates
- Asana, Status updates: https://asana.com/features/project-management/status-updates
- Loomio, Intro to decisions: https://www.loomio.com/docs/en/user_manual/polls/intro_to_decisions
- CampusGroups, Attendance Tracking: https://readyedu.atlassian.net/wiki/spaces/CGSD/pages/362971345/Attendance+Tracking
- Anthology Engage, Reports overview: https://help.anthology.com/engage/en/reports-overview.html
- ADR-0058 (Panel oturumu), ADR-0062 (saklama süreleri), ADR-0065 (ekip liderleri, ata kalıtımı, ekip ayarı), ADR-0067 (News ve Team mail), ADR-0070 (bildirim servisi), ADR-0077 (DK okur, yazmaz), ADR-0078 (Membership term), ADR-0095 (Check-in defteri).
