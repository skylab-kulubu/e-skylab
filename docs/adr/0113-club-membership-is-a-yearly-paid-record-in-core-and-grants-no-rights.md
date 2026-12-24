---
status: accepted
---

# Kulüp üyeliği core'da tutulan, ücretli ve yıllık bir kayıttır; yetki vermez, tarihi geçince kendiliğinden düşer

"Üye" sözcüğü bugün iki ayrı kümeye deniyor. Panelde ve haber kitlesinde SKY LAB hesabı olan herkes, form duyurusunda ekipte ya da yönetimde olan kişi üyedir. Kulübe ücret ödeyerek üye olmanın ise hiçbir kaydı yok. Bu yüzden "bu yıl kaç üyemiz var", "kim ödedi" ve "bu haber yalnız üyelere gitsin" soruları cevaplanamıyor.

Üyelik Keycloak'taki gruplardan okunamaz: grup yetki taşır, ödeme tarihi ve tutar taşımaz. Var olan kümelerden birini sessizce "ödeyen"e çevirmek de olmaz; posta yanlış kişilere gider, sayılar anlam değiştirir.

## Karar

1. **Üyelik, var olan iki kümeden ayrı üçüncü bir kümedir.** Eski kümelerin anlamı değişmez. Üye olmak için hesap ya da ekip gerekmez; hesabı olmak ya da ekipte olmak da kişiyi üye yapmaz.

   | Ekranda | Kim | Nereden okunur |
   |---|---|---|
   | Kayıtlı kişi | hesabı `UYELER` ağacında olan herkes, kendi kaydolan da (sözlükte Member) | Keycloak, `UYELER` ağacı |
   | Ekip üyesi | bir ekipte, alt ekipte, lider ya da yönetim grubunda olan | Keycloak grupları |
   | Üye, "2026–2027 yılı üyesi" | o yılın ücreti işlenmiş kişi | core'daki üyelik kaydı |

2. **Üyelik core'daki bir kayıttır, Keycloak'ta grubu ya da rolü yoktur.** Kayıt kişiyi, yılı, tutarı, ödeme yolunu, parayı kimin hangi gün aldığını ve sisteme kimin yazdığını tutar.
3. **Üyelik yetki vermez.** Ödemeyen ekip üyesi ekibinde ve yetkileriyle kalır; ödeyen kişi bir ekibe ya da role girmiş olmaz. İlk sürümde etkinliğe kayıtta üye ile üye olmayan arasında fark yoktur. Sonraki bir sürümde etkinliği düzenleyen, kaydı yalnız üyelere açabilir; o zaman bakılan şey etkinliğin kendi koşuludur, kişinin yetkisi değil.
4. **Üyelik yalnız tarihe bakar.** YK ya da ADMIN her yılın ilk gününü, son gününü ve ücretini girer. Kişi, kaydı yazıldığı andan yılın son gününe kadar üyedir; son günün sonunda (Europe/Istanbul) üyelik kendiliğinden düşer, bunun için bir iş koşmaz.
   - Bu tarihler Season kaydına eklenecek yeni alanlardır; Season'ın bugünkü etkinlik işaretinden ve bitiş tarihinden ayrıdır. Bugünkü iki alan yönetim görevlerinin süresini belirler ve yeni Season, eskisi bitmeden etkin yapılır. Üyelik onlara baksaydı devir günü herkes üyelikten düşerdi.
   - İki yılın üyelik aralığı çakışamaz.
   - Başlamamış yıla üye yazılmaz. Geçmiş yıla yalnız o yıl içinde alınmış, geç yazılan ödeme yazılır.
5. **Ödeme sistemin dışında alınır, yetkili kişi panelden işler.** YK ve ADMIN ile YK'nın bu iş için yetki verdiği kişiler kaydeder. Yıl ayarını ve iptali yalnız YK ve ADMIN yapar; DK okur. Tutar elle yazılmaz, yılın ayarından gelir ve kayda kopyalanır; ücret sonradan değişirse eski kayıt değişmez.
6. **Ücret geri verilmez, kayıt silinmez.** Vazgeçen kişi yıl sonuna kadar üye kalır. İptal yalnız yanlış girilmiş kayıt içindir; iptal edilen kayıt listede öyle görünür.
7. **Hesabı olmayan kişi de üye olabilir.** Kayıt ad ve e-postayla yazılır, kişi o an üyedir. Kayıt, adresi doğrulanmış olarak tutan tek hesaba bağlanır; kural [misafir biletinin hesaba bağlanmasıyla](0094-guest-tickets-and-certificates-are-linked-to-the-account-of-the-verified-address.md) aynıdır. Bağlanınca kayıttaki ad ve e-posta boşalır. Doğrulanmamış ya da iki hesapta olan adres bağlanmaz.
8. **Kimin ödemediğini herkes görmez.** Ekip listesindeki "Üye değil" işaretini yalnız ekibin lideri ile YK, DK ve ADMIN görür; ekip arkadaşları görmez, kayıt yetkisi de bu işareti açmaz. Üyelik kayıtlarını, tutarı ve parayı alanı yalnız YK, DK, ADMIN ve kayıt yetkisi verilen kişi görür. Kişi kendi ekranında kendi durumunu ve tutarını görür. Üyelik yılı açıkken üye olmayan ekip üyesi orada, ödemesi işlenene kadar kapatamadığı bir uyarı görür.
9. **Haberde iki ayrı kitle olur:** kayıtlı herkes (bugünkü kitle, aynı kişiler) ve bu yılın üyeleri. Yılın hangisi olduğuna gönderim anında bakılır. İkisinde de iletişim tercihi ve çıkış bağlantısı geçerlidir. Hesabını henüz açmamış üyenin haber kitlesine girmemesi önerilen kuraldır, kesinleşmedi.
10. **Form duyurusu ekipte olana ve bu yılın üyesine ayrı izin aranmadan gider.** Geri kalan herkes, hesabı olsun olmasın, yalnız Davet onayı verdiyse alır. Duyuruyu kapatan kişi hiçbir durumda almaz. Kişinin üyeliğine gönderim anında bakılır; üyelik bitince ya da iptal edilince yeniden izin aranır.
11. **Yenileme postası kendiliğinden gitmez.** YK ya da ADMIN istediği gün panelden gönderir. Geçen yılın üyelerinden bu yıl yenilememiş olanlara gider; duyuru sayılır ve kişinin tercihine uyar. Hesabını açmamış üyeye gitmemesi önerilen kuraldır, kesinleşmedi.
12. **Ekranda "sezon" değil "yıl" yazar:** "2026–2027 yılı üyesi". `Season` kodda ve sözlükte kalır.

## Uygulama durumu (2026-12-24)

Bu bir karardır; hiçbir maddesi henüz yazılmadı. Bugün core'da üyelik kaydı yoktur, haberin tek kulüp geneli kitlesi kayıtlı herkestir ve ekranlarda bu kümeye hâlâ "üye" denir. Form duyurusunda izin bugün yalnız hesabı olmayan adreste aranır.

## Consequences

- **core.** Season'a üyelik ayarı, üyelik kaydı, bağlama geçişi, kişinin kendi durumunu okuduğu uç, yeni haber kitlesi. Alıcı sorgusunun cevabında ekip üyeliğini söyleyen `member` alanının anlamı değişmez; yanına üyeliği söyleyen ayrı bir alan gelir. Hesap silme ve saklama işi, üyelik kaydıyla birlikte gelir.
- **Keycloak.** Üyelik için grup açılmaz. Yalnız üyeliği işleyen ve yöneten kişiler için iki core rolü gelir; onlar da [her yetki gibi gruptan](0076-permissions-come-only-from-groups-and-the-console-uses-separate-master-accounts.md) verilir.
- **SkyNotify.** Yeni kitleyi ve form duyurusunun yeni kuralını tanır. Yeni alanı göndermeyen bir core karşısında yalnız ekip üyesi izinden muaf olur; bilgi yokken kimse muaf sayılmaz.
- **Panel ve Hesap Merkezi.** Üyelik sayfası, yıl ayarı, kişinin kendi durumu ve uyarı. Panelde bugünkü "üye" sayısının adı "kayıtlı kişi" olur, sayı değişmez; yılın üyeleri ayrı bir sayıdır.
- **SkyApp.** Kişinin durumunu aynı uçtan okuyabilir.
- **Ekler.** [Saklama kuralları ve önerilen süreler](0062-retention-periods-and-periodic-destruction.md), [haber kitlesi](0067-news-and-announcements-are-mailed-through-skymail-and-core-picks-the-audience.md) ve [form duyurusu](0087-forms-keeps-its-own-mail-and-sends-it-to-skymail-core-stays-out.md) kararlarına bu kararın eki yazıldı.
- **CONTEXT.md.** Yeni: Registered person, Club membership, Year member, Season. Değişen: Member, Contact consent, Self-registration, SkyPass, Promote, Membership term, Season handover, News send, Form respondents audience, Active member.

## Endüstri uygulamasıyla karşılaştırma

Karşılaştırma, dernek ve kulüplerin kullandığı açık kaynak CiviCRM'in üyelik belgeleriyle yapıldı.

**Uyanlar**

- Üyelik sabit bir takvim tarihinde biter (CiviCRM'de `fixed` dönem).
- Elden alınan ödeme üyelik kaydıyla birlikte elle işlenir.
- Üyelik durumu tarihten hesaplanır; iptal ayrı bir durumdur ve elle verilir.

**Sapmalar**

1. **Bitişten sonra ek süre yok.** CiviCRM'de bitişten sonra bir "Grace" durumu vardır. Bizde üyelik yılın son günü biter; gerekirse yönetim yılın bitiş tarihini değiştirir.
2. **Yıl sonuna doğru ödeyen sonraki yılı almaz.** CiviCRM'de belli bir günden sonra gelen kişi bir sonraki dönemi de alabilir. Bizde her ödeme alındığı günün yılına yazılır.
3. **Durum elle değiştirilemez.** CiviCRM yöneticinin durumu tarihten bağımsız sabitlemesine izin verir. Bizde yalnız kayıt eklenir ya da iptal edilir.

## Considered Options

- **Üyeliği Keycloak grubu yapmak:** her yıl toplu ekleme ve çıkarma ister, tutarı ve ödeme gününü tutamaz ve ödemeyi yetkiye bağlar. Reddedildi.
- **`Member`'ın anlamını "ödeyen"e çevirmek:** haber kitlesi, sayılar ve onlarca kural sessizce değişirdi. Reddedildi.
- **Etkin Season'a bakmak:** devir günü herkes üyelikten düşerdi. Reddedildi.
- **Season'dan ayrı bir üyelik yılı kaydı:** panelde iki ayrı yıl listesi olurdu. Reddedildi.
- **Ödemeyeni ekipten çıkarmak ya da yetkisini kısmak:** ekip işi ödemeye bağlanırdı. Reddedildi.
- **Kartla ödeme:** ilk sürümde yok; kayıt modeli sonra eklenmesine engel değil.

## Kaynaklar

- [CiviCRM: Defining memberships](https://docs.civicrm.org/user/en/latest/membership/defining-memberships/)
- [CiviCRM: Manual entry of memberships](https://docs.civicrm.org/user/en/latest/membership/manual-entry-of-memberships/)
