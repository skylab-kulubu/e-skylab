# Güvenlik politikası

*To report a vulnerability, e-mail info@yildizskylab.com with a subject that
starts with `[SECURITY]`. Do not open a public issue.*

Bu politika SKY LAB platformunun bütün ürünlerini kapsar:
[depo kataloğundaki](docs/repositories.md) aktif platform depoları ve
`yildizskylab.com` altında çalışan servisler.

## Açık bildirmek

Güvenlik açığını herkese açık bir issue'da, PR'da ya da tartışmada **yazma**.

**E-posta:** `info@yildizskylab.com`; konu satırı `[GÜVENLİK]` ile başlasın.
Bu adres kulübün ortak kutusudur; bildirimi platform ekibine o iletir.

Bildirimde şunlar olsun:

- etkilenen ürün, adres ya da depo;
- açığı yeniden üretme adımları;
- olası etkisi (kim, neye erişebiliyor);
- sana nasıl dönüleceği.

Bildirime başkasının kişisel verisini, parolasını ya da token'ını koyma. Kanıt
için böyle bir veri gerekiyorsa önce yaz; nasıl paylaşılacağını birlikte
belirleriz.

## Ne olur

Bildirimin alındığını yanıtlarız, değerlendirmeyi ve düzeltmenin durumunu
seninle paylaşırız. Düzeltme yayına girmeden açığı herkese duyurmamanı isteriz.
İstersen düzeltmenin duyurusunda adın teşekkürle anılır.

## Desteklenen sürüm

Her ürünün production'da çalışan sürümü. Eski sürümlere ayrı yama çıkılmaz;
düzeltme bir sonraki yayınla gelir.

## Denerken

- Yalnız kendi hesabınla dene; başkasının verisine erişme, değiştirme, silme.
- Servisi yavaşlatan ya da durduran deneme (yük, DoS) yapma.
- Kişisel veriye eriştiğini fark edersen dur ve bildir.
- Kendi bilgisayarında denemek için platformun yerel kurulumu:
  [deploy/quickstart](deploy/quickstart/README.md).

## Kapsam dışı

- Üçüncü taraf hizmetlerin kendileri (Microsoft 365, Cloudflare, GitHub); bu
  hizmetlerdeki açıkları kendi sahiplerine bildir.
- Sosyal mühendislik, fiziksel erişim.
- Etkisi gösterilmemiş otomatik tarama çıktıları.
