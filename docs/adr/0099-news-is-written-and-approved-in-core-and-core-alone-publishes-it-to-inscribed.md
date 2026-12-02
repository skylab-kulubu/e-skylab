---
status: accepted
---

# Haber ve duyuru core'da yazılır ve YK onaylar; yayımlanmış hâlinin tek deposu inscribed'dır ve ona yalnız core'un yayıncısı yazar

ADR-0011 kulüp duyurularını CMS'in News koleksiyonu yaptı. ADR-0056 News'i stok inscribed'a taşıdı; ADR-0067 haber ve duyuruyu tek koleksiyonda iki tür olarak tanımladı ve yetkiyi inscribed'a bıraktı. O gün News'i yalnız Privileged yazıyordu ve onay istenmiyordu.

İstek (2026-12-02): ekipler kendi sitelerinde haber ve duyuru paylaşabilmeli, her paylaşım YK onayından geçmeli; aynı sistemle ana sitede de. Haber dosya, fotoğraf ve bağlantı taşıyabilmeli, SkyNotify ile toplu posta olarak gidebilmeli, Forms'a, Event'e ve Season'a bağlanabilmeli; sektörde nasıl yapılıyorsa öyle. News inscribed'da kalmalı.

Sektörde onay yalnız sunucuda zorlanırsa onaydır: taslak herkese açık okumada görünmez, durum geçişi yetkiyle korunur, sürüm geçmişi tutulur. Sanity'nin belgesi bunu açıkça yazar: iş akışı istemcide çalışıyorsa onu atlayan bir istemci için yalnız tavsiyedir; zorlanan tek şey veri deposunun erişim kuralıdır. inscribed'da kayıt bazında kural, durum süzgeci, durum geçişi yetkisi, paylaşılan taslak ve sürüm geçmişi yok; kayıt verisine durum yazmak taslağı anonim okumaya açar. inscribed'ın koleksiyon erişim kuralı ise her yazma yolunda uygulanır ve yazanı token'ındaki istemciye (`azp`) göre ayırabilir.

Karar (2026-12-02: yayımlanmış haber inscribed'da kalır, iş akışı core'a gelir; YK üyesi kendi yazdığını onaylayabilir ve kayıt bunu gösterir; varsayılan yazar Leader'lardır, ekip ayarıyla üyeler de yazar ve önce Leader'dan geçer):

1. **Yayımlanmış News'in tek deposu inscribed'dır.** Siteler, SkyApp ve SkyNotify News'i bugünkü gibi inscribed'dan okur. inscribed'da yalnız yayımlanmış veri durur.
2. **News'in iş akışı core'dadır.** Taslak, sunum, ön onay, onay, sürüm, denetim, zamanlama ve Event, Season, Form ve ekip bağları core'dadır. İnsanlar News'i core'da yazar. Taslak ve onay bekleyen sürüm inscribed'a hiç yazılmaz.
3. **inscribed'a yalnız core'un yayıncısı yazar.** News koleksiyonunun oluşturma ve yazma kuralı, core'a ayrılmış tek bir Keycloak istemcisine (News publisher) daralır. Bu bir koleksiyon tanımı değişikliğidir; inscribed'ın kodu değişmez. Privileged dahil hiçbir kişi, ana sitenin çekmecesi ve SkyApp dahil hiçbir istemci News'e doğrudan yazamaz.
4. **Senkron tek yönlüdür.** core onaylanan sürümü zamanı gelince inscribed'a yazar, günceller ya da arşivler (yayından kaldırma). Her yazım aynı veritabanı işleminde bir giden kutusu satırıdır; tam veriyle ve inscribed'ın sürüm denetimiyle yapılır, tekrar edilebilir, başarısızsa yeniden denenir. Her gece bir tutarlılık denetimi iki tarafı karşılaştırır; farkta core'un hâli geçerlidir ve olay kaydedilir.
5. **Zaman core'dadır.** Zamanlanmış sürüm saatinden önce inscribed'a yazılmaz; duyurunun bitiş saatinde kayıt arşivlenir; öne çıkarma süresi bitince kaldırılır. Okuyucular tarih süzmek zorunda değildir.
6. **Yazar Leader'dır; ekip seçerse üyeler de yazar.** Ekip News'ini o ekibin ve atalarının Leader'ları yazar ve YK'ya sunar; liderlik core'un güncel Keycloak üyeliği okumasından gelir (ADR-0065 karar 3), Leader gruplarına rol eşlenmez. Ekip ayarı "Haber yazabilenler: Tüm üyeler" açıksa üyeler de yazar; üyenin sürümü önce ekibin Leader'ının ön onayından (Leader review), sonra YK onayından geçer. Ayar varsayılan olarak "Liderler ve koordinatörler"dir; onu ekibi yöneten değiştirir (ADR-0065'in 2026-12-02 eki). Kulüp News'ini ve her ekibinkini `news:manage` sahipleri (ADMIN, YK) yazar. DK okur, yazmaz (ADR-0077).
7. **Onaylayan YK'dır.** `news:approve` (ADMIN, YK). Onaylayan kişi değil gruptur; herhangi bir üyesi onaylar. YK üyesi kendi yazdığını da onaylayabilir; kayıt bunu "kendi onayı" diye yazar. Kimse akışı atlamaz.
8. **Yayındaki News değişince canlı sürüm yerinde kalır,** değişiklik yeni sürümdür ve yeniden onaya gider. Görünürlüğü yalnız azaltan değişiklik (Restrictive change: yayından kaldırma, yüzeyden çıkarma, bitişi öne çekme, öne çıkarmayı bitirme, görsel ya da ek kaldırma, gönderilmemiş e-posta isteğini geri çekme) onay istemez; yazar, sahip ekibin Leader'ları, YK ve ADMIN yapar, denetime düşer. Değişikliğin hangisi olduğuna core karar verir.
9. **Tek kayıt, çok yüzey; tek onay.** News'in yayın yüzeyleri (ana site, ekip ya da etkinlik sitesi, SkyApp) kayıttadır ve okuyucular onlarla süzer. Bir ekip kendi sitelerini, ana siteyi ve SkyApp'i hedefleyebilir. YK tek onayla bütün yüzeylere ve e-postaya karar verir; daraltabilir, genişletemez. Ana sitede öne çıkarmayı (bitiş tarihli, aynı anda en çok 5) yalnız YK verir.
10. **"Yayınla ve e-postala" News onayının parçasıdır.** Yazar e-posta isteğini sürüme ekler, YK web ile birlikte onaylar ya da çıkarır. Sürüm inscribed'a yayımlandıktan sonra core gönderimi SkyNotify'a bırakır; SkyNotify kaydı inscribed'dan okur, sürümü denetler ve isteği ikinci kez Mail onayına sunmaz. Kitle ve kategori kuralları ADR-0067'deki gibidir.
11. **Görünürlük kararı aynen (ADR-0067 karar 2–3).** İlk adımda her News herkese açıktır. Üyeye ve ekibe özel News, inscribed'ın kayıt bazında okuma kuralı ve sızıntı testleri geldiğinde açılır.
12. **Medya core'dadır.** Görsel ve dosya iki yeni Media purpose'la yüklenir (`news_image`, `news_file`; dosya virüs taramalı; ADR-0052'nin 2026-12-02 eki); core bağlar ve temizler, inscribed adresleri tutar. Kapak görselinin alt metni zorunludur. Tek başına öne çıkan tanınabilir bir kişinin göründüğü görselde "izin alındı" işareti zorunludur; görseli kaldırma isteği onaysızdır.
13. **Her geçiş denetlenir, her sürüm saklanır.** Geçiş ve denetim satırı aynı işlemde yazılır. Sürümler karşılaştırılır ve geri yüklenir; geri yüklenen sürüm yeniden onaya gider.

Nasıl:

- **core.** News, sürüm, denetim ve giden kutusu tabloları; yönetim uçları; zamanlayıcı; yayıncı ve tutarlılık denetimi; bildirimler (ADR-0070'e göre SkyNotify'dan); SkyNotify'a gönderim işi; saklama ve hesap silme adımı; yayın yüzeyi yapılandırması. Bir anahtarın arkasında açılır.
- **Keycloak.** core client'ında `news:approve` ve `news:manage` (ADMIN ve YK köklerine eşli). Ayrı bir yayıncı istemcisi: token'ı yalnız kendi kimliğiyle alır, yalnız inscribed'a içerik yazma yetkisi taşır; başka yetkisi yoktur, sırrı başka bir işte kullanılmaz.
- **inscribed.** News tanımı yeni alanlarla genişler (tür, yayın ve bitiş tarihi, öne çıkarma bitişi, kapak alt metni, galeri, ekler, bağlantılar, düğme, sahip ve ilgili ekipler, Event, Season, Form bağlantısı, yüzeyler, görünürlük, canonical, SEO, core kimliği ve sürümü). Slug'ı core seçer. Oluşturma ve yazma kuralı yayıncı istemcisine daralır. İş akışı alanları tanıma girmez. Kod değişmez.
- **SkyNotify.** Bugünkü "haberden gönder" yolu core'un gönderim işini de kabul eder: beklenen sürüm, sunan, onaylayan ve tekrar anahtarı ile; Mail onayı yok.
- **Yönetim paneli.** News editörü, lider ön onay ve YK onay kuyrukları, sürüm geçmişi, denetim, ekip ayarı. Eski, inscribed'a yazan haber ekranı kalkar.
- **Siteler ve SkyApp.** Okuma aynen; yüzeye göre süzer. SkyApp'in News'e doğrudan yazması biter.

## Consequences

- **ADR-0011:** "Duyurular CMS News'tir" aynen. "Core Go does not grow an announcements module" daralır: core News'in iş akışını tutar; yayın deposunu ve herkese açık okumayı tutmaz.
- **ADR-0014:** "Club-wide News ... Privileged groups only" yerine: News'e inscribed'da yalnız core'un yayıncısı yazar; kimin yazıp kimin onayladığına core karar verir. Sayfa blokları kuralı değişmez.
- **ADR-0031:** Mail onayı SkyNotify'da kalır. News'ten doğan e-posta News onayıyla gelir; SkyNotify onu Mail onayına sunmaz.
- **ADR-0052:** iki yeni Media purpose.
- **ADR-0056:** News'in yazma kuralı yayıncıya daralır; SkyApp'in ve site çekmecesinin News yazması biter. Okuma, tenant'lar, Teams ve sayfa blokları aynen.
- **ADR-0062:** News saklama satırları (ek).
- **ADR-0065:** istisna eki: ekip ayarı "Haber yazabilenler" yetkiyi genişletir ama ekibi yöneten (Leader, üst ekip Leader'ları) ve Privileged yazar; korunan grupta yalnız Privileged; okunamazsa "Liderler ve koordinatörler".
- **ADR-0067:** karar 1'in "yetkiye inscribed karar verir" kısmı core'a geçer, tek yayın kaynağı inscribed aynen; karar 2–3 aynen; karar 4 değişir (e-posta isteği News onayında, SkyNotify yürütür; YK yayımlanmış bir haberi SkyNotify'dan yeni bir kitleye de gönderebilir). "Açık" bölümündeki kalıcı taslak ve zamanlanmış yayın soruları core'da kapanır.
- **SkyNotify'da haber için ayrı Mail onayı kurulmaz.** Haberin e-postası onayını News onayında alır.
- **İki depo.** Yayımlanmış veri core'da ve inscribed'da durur; senkron core'un sorumluluğudur. inscribed'da `UpdatedBy` yayıncıdır; gerçek yazar ve onaylayan core'dadır.
- **CONTEXT.md:** News yeniden tanımlanır; News version, News approval, Leader review, News publisher, Publishing surface, Featured, Restrictive change eklenir; News send güncellenir.

## Endüstri uygulamasıyla karşılaştırma

İş akışını yayın deposundan ayırmak sektörde bilinen bir kalıptır: içerik bir yerde yazılır ve onaylanır, okuyucuların okuduğu depoya yayımlanır.

**Uyanlar:**
- Delivery yalnız yayımlanmışı verir (Contentful Delivery ve Preview ayrımı, Ghost Content API).
- Zorlama veri deposunun erişim kuralındadır (Sanity'nin iş akışı uyarısı).
- Zamanlanmış yayın, saatinde yapılan bir yayımlama eylemidir (Contentful scheduled actions).
- Yazım ve onay bir katmanda, kanallar ayrı depolarda; tek onay bütün kanalları kapsar (Viva Amplify).
- Canlı sürüm kalır, değişiklik ayrı taslaktır (Drupal forward revision, Strapi Modified).
- Kaynak kopyayı hedefe iter, kopya kaynağa bağlı kalır (WordPress Distributor).
- Yazar ile yayıncı ayrıdır (WordPress Contributor, Ghost Contributor); alan sahibi üyelerine yetki açar (Microsoft Teams, Drupal Group); sıralı onay seviyeleri (Anthology Engage).
- Öne çıkarma süreli ve sınırlıdır (SharePoint boost); geri yükleme yeni sürüm olur (SharePoint).

**Sapmalar:**
1. **Senkron iki ürün arasındadır.** Contentful ve Sanity'de yayın aynı ürünün içindedir; bizde core ile inscribed arasında ve bizim sorumluluğumuzdadır. Giden kutusu, sürüm denetimi ve gece tutarlılık denetimiyle kapatılır.
2. **İçeriğin durduğu üründe düzenleme kapalıdır.** WordPress ve Ghost'ta içerik durduğu yerde düzenlenir; bizde inscribed'da News düzenlenemez, akış atlanamasın diye.
3. **Ana siteye çıkış onaylıdır.** SharePoint'te bağlı sitenin haberi hub'a onaysız akar; hub bir intranettir, ana site herkese açıktır.
4. **Görünürlüğü azaltan her değişiklik onaysızdır.** SharePoint sayfa onayında her değişiklik onaya gider.
5. **YK yüzeyleri daraltabilir.** Amplify'da kısmi onay yok.
6. **Onaylayan bir gruptur, devir yoktur;** YK üyesi kendi yazdığını onaylayabilir ve kayıt bunu gösterir. Contentful'da yöneticiler akışa hiç bağlı değildir.

## Considered Options

- **İş akışını inscribed'a eklemek** (kayıt bazında kural, durum süzgeci, geçiş yetkisi, paylaşılan taslak, sürüm geçmişi): doğru yer, ama CMS'in kendi yol haritasına bağlı ve takvimi belirsiz; liderliğin inscribed'da token'dan ayrıca okunması ikinci bir liderlik kuralı demektir.
- **News'i tamamen core'a almak:** tek depo olurdu, ama News'in inscribed'da kalması gerekiyor; okuyucuların yolu değişirdi.
- **Durumu kayıt verisine yazıp okuyucuda süzmek:** anonim okuma taslağı döndürür.
- **Onayı yalnız yönetim panelinde zorlamak:** yazma kuralındaki herkes API ile atlar.
- **Yayıncı olarak core'un genel servis hesabını kullanmak:** o hesap başka işler için başka yetkiler taşır. Haber yazma ayrı bir kimlikte, yalnız bu iş için gereken yetkiyle durur.
- **E-postayı SkyNotify'da ayrı Mail onayıyla göndermek:** aynı içerik için iki kuyruk ve iki karar.
