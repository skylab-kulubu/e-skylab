---
status: accepted
---

# Bildirim türünün kutu metni ve kanalları SkyNotify panelinden düzenlenir, seed bu değişikliği sessizce ezmez; elle gönderim uygulama içi kutuya da yazabilir

[İletişim tek servistir](0070-communication-is-one-service-core-says-what-and-to-whom-the-service-picks-the-channel.md): core ne olduğunu ve kime gideceğini söyler, SkyNotify kanalı, zamanı ve metni seçer. Bir bildirim türünün kutu metni (başlık, özet, bağlantı) ve kanalları bugün yalnız depodan, seed ile yazılıyor. Seed var olanın üzerine koşulsuz yazar ve panel türleri yalnız gösterir. Bir cümleyi düzeltmek yeni sürüm ister. Elle gönderimler de yalnız e-postaya gider; "Bildirimlerim" kutusuna yazamaz.

## Karar

1. **Operatör kutu metnini ve kanalları panelden değiştirir.** `skynotify:templates:write` sahibi bir türün kutu metnini ve varsayılan kanallarını (`email`, `inbox`) düzenler. Kategori, zorunluluk ve şerit core ile sözleşmedir; onları yalnız seed yazar.
2. **Zorunlu türde e-posta kapatılamaz.** Kutu her türde açılıp kapatılabilir. Her türde en az bir kanal açık kalır.
3. **Seed operatörün değişikliğini sessizce ezmez.** E-posta şablonlarındaki kural ([depo ve panel birlikte yazar](0047-repo-and-skymail-both-write-mail-templates-no-silent-overwrite.md)) türlere genişler: operatör son seed'den sonra türü değiştirdiyse seed reddeder ve bunu raporlar. Ezmek açık bir seçenektir. Her yazım bir revizyondur ve operatörün metni zorlamadan sonra da geri yüklenebilir.
4. **Kutu metni yalnız türün bilinen değişkenlerini kullanır.** Seed türün örnek değişkenlerini de yazar. Panel ve sunucu bilinmeyen değişkeni kaydetmez; yoksa hata ancak gönderimde, bütün alıcılarda birden görülürdü. Bağlantının açık yönlendirme yapamaması kuralı aynen kalır.
5. **Değişiklik ileriye etkilidir.** Yazılmış kutu öğeleri değişmez.
6. **Elle gönderim kutuya da yazabilir.** Gönderen e-posta ve kutu kanallarını seçer, kutunun metnini yazar.
   - Öğe yalnız hesabı bilinen alıcıya yazılır: Keycloak grubu, core'un çözdüğü kitle, formun hesaplı yanıtlayanı. Posta listesine ve elle yazılan adreslere kutu kanalı açılmaz.
   - **Kutu e-postanın kitlesine gider.** O kategoriyi kapatan ya da postadan çıkan kişiye kutu da yazılmaz. Yalnız adresi olmadığı ya da adresi bastırıldığı için e-posta alamayan kişi kutuyu alır.
   - Otomatik bildirimde kural değişmez: kutu orada tercihe bakmaz.
   - Gönderim iptal edilirse yazılmış öğeler kalır; iptal yalnız bekleyen e-postayı durdurur.
7. **Mail onayı kanalları da taşır.** Onaycı seçilen kanalları ve kutu metnini görür, kutu metnini düzenleyebilir; düzenleme kaydedilir.
8. **Kutunun okunması raporlanmaz.** Rapor kanal başına yazılan ve atlanan sayıyı gösterir. Kimin okuduğu gösterilmez.

## Uygulama durumu (2026-12-26)

Kararın kodu, karar 6'nın aşağıda söylenen bir parçası dışında, SkyNotify'ın iki deposunun `main` dalındadır.

- **Tür düzenleme (1–5) ayar istemez.** Operatör kutu metnini ve kanalları panelden değiştirir, önizler ve eski bir sürüme döner. Seed onun değişikliğini ezmez: `409 notification_type.seed_conflict` alır, ezmek için `force=true` gerekir.
- **Elle gönderimin kutuya yazması (6–8) ayar ister:** `MANUAL_INBOX_CHANNEL=on`. Varsayılanı `off`'tur; kapalıyken kutu isteyen gönderim `400 send.inbox_not_enabled` alır.
- **Kutu kanalı alamayanlar:** posta listesine, tek tek yazılan adreslere ve form yanıtlayanlarına giden gönderim (servis bunlarda yalnız adresi tutar), core'da onaylanan haber ve ticari içerikli gönderim. Karar 6'nın saydığı hesaplı form yanıtlayanı bu yüzden henüz kutuya öğe almaz.

Ayrıntılar skynotify-backend'de: [bildirim türleri](https://github.com/skylab-kulubu/skynotify-backend/blob/main/docs/notifications.md), [uygulama içi kutu](https://github.com/skylab-kulubu/skynotify-backend/blob/main/docs/inbox.md).

## Consequences

- **SkyNotify.** Türde revizyon ve örnek değişkenler, revizyon tablosu, düzenleme, önizleme ve geri yükleme uçları; seed çakışmasında 409. Gönderimde ve onay isteğinde kanallar ve kutu metni. Kutu öğesi ya bir bildirimden ya bir gönderimden gelir, ikisinden birden değil.
- **SkyNotify paneli.** Tür ayrıntısı, kutu metni editörü, revizyon geçmişi, gönderim formunda ve onay ekranında kanal seçimi. Sayılar kanal başına gösterilir.
- **Template seed.** Örnek değişkenleri yazar ve tür çakışmasını şablonlardaki gibi raporlar.
- **İstemciler (Hesap Merkezi, SkyApp).** Elle gönderimin öğeleri iki yeni tür anahtarıyla gelir: haber ve operatör gönderimi.
- **Saklama değişmez.** Elle gönderimin kutu öğesi de en çok 90 gün kalır ve hesapla birlikte silinir.
- **CONTEXT.md.** "Inbox item", "Notification type" ve "Mail onayı" güncellenir.

## Endüstri uygulamasıyla karşılaştırma

**Uyanlar**

- Bildirim platformlarında kanal metni panelden düzenlenir, sürümlenir ve önceki sürüme dönülür (Knock).
- Aynı içeriğin hem panelden hem depodan yönetilebilmesi (Knock'ın komut satırı aracı içeriği depoya çeker ve geri yükler).
- Metnin yayımlanmadan önce örnek veriyle önizlenmesi.

**Sapmalar**

1. İki yazıcı aynı ortama yazar; çakışma ortam ayrımıyla değil seed'in reddiyle görünür kılınır.
2. Kutunun okunma sayısı kişisiz olarak da raporlanmaz. Bildirim platformları bunu genelde gösterir; burada [açılma ve tıklama kaydının](0074-skymail-records-opens-and-clicks-per-person-and-members-object-in-account-center.md) kapsamı e-postayla sınırlı kalır.

## Considered Options

- **Metni yalnız depodan yazmak:** her cümle düzeltmesi yeni sürüm olur. Reddedildi.
- **Metni yalnız panelden yazmak:** bütün türlere birden dokunan düzeltme depodan gelemez.
- **Elle gönderimde kutuyu tercihten bağımsız yazmak:** kişinin "bunu bana gönderme" seçimiyle çelişir. Reddedildi.
- **Elle gönderimi yapay bir bildirim olarak kaydetmek:** kutunun tek kaynağı kalırdı, ama aynı gönderimin kaydı iki yere bölünürdü.

## Kaynaklar

- [Knock: Commits](https://docs.knock.app/version-control/commits)
- [Knock: CLI overview](https://docs.knock.app/cli/overview)
