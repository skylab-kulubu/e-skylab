# Repository catalog

Bu katalog SKY LAB organizasyonundaki tüm eğitim, yarışma ve dönemsel etkinlik
depolarını değil, ortak kulüp platformunu oluşturan ürünleri kapsar. Diğer
çalışmalar [GitHub organizasyonunda](https://github.com/skylab-kulubu) bulunur.

## Aktif platform

| Depo | Sorumluluk | Ana yüzey |
| --- | --- | --- |
| [`e-skylab`](https://github.com/skylab-kulubu/e-skylab) | Platform mimarisi, depo kataloğu, ortak alan dili, ADR'ler ve geliştirici portalı (API ve olay katalogları) | Bu hub; API belge sayfası `api.yildizskylab.com/` ([ADR-0102](adr/0102-the-api-reference-lives-at-the-api-root-and-each-service-serves-its-own-openapi-document.md)) |
| [`e-skylab-keycloak`](https://github.com/skylab-kulubu/e-skylab-keycloak) | Keycloak imajı, login teması, SPI'lar ve realm uzlaştırması | `e.yildizskylab.com` |
| [`account-center`](https://github.com/skylab-kulubu/account-center) | Hesap, güvenlik, oturum ve self-servis BFF/UI | `my.yildizskylab.com` |
| [`core-backend`](https://github.com/skylab-kulubu/core-backend) | Kulüp, etkinlik, bilet, katılım, sertifika, SkyPass ve kısa link alanı | `api.yildizskylab.com` |
| [`core-frontend`](https://github.com/skylab-kulubu/core-frontend) | Kulüp yönetim ve etkinlik operasyon paneli | `admin.yildizskylab.com` |
| [`sky-app`](https://github.com/skylab-kulubu/sky-app) | Üye ve personel mobil uygulaması | iOS / Android |
| [`skylab-site`](https://github.com/skylab-kulubu/skylab-site) | Genel kulüp sitesi ve insan dostu sertifika doğrulama sayfaları | `yildizskylab.com`, `/c/*` |
| inscribed (kulüp dışında bakılan stok imaj) | CMS: site içeriği; haber ve duyurunun yayımlanmış hâli ([ADR 0056](adr/0056-cms-is-stock-inscribed-cms-backend-is-retired.md), [ADR 0099](adr/0099-news-is-written-and-approved-in-core-and-core-alone-publishes-it-to-inscribed.md)) | `api.yildizskylab.com` altında |
| [`forms-backend`](https://github.com/skylab-kulubu/forms-backend) | Form, şablon ve yanıt alanı | Forms API |
| [`forms-frontend`](https://github.com/skylab-kulubu/forms-frontend) | Form oluşturma, doldurma ve yönetim arayüzü | `forms.yildizskylab.com` |
| [`skynotify-backend`](https://github.com/skylab-kulubu/skynotify-backend) | SkyNotify (24 Kasım 2026'ya kadar adı SkyMail'di, depo adı `skymail-backend`; [ADR 0091](adr/0091-skymail-is-renamed-skynotify-and-the-name-skymail-goes-to-the-club-mailbox.md)): bildirim ve posta taslağı, liste, onay ve gönderim API'si | SkyNotify API |
| [`skynotify-frontend`](https://github.com/skylab-kulubu/skynotify-frontend) | SkyNotify konsolu: bildirim ve posta operasyon arayüzü (eski depo adı `skymail-frontend`; [ADR 0091](adr/0091-skymail-is-renamed-skynotify-and-the-name-skymail-goes-to-the-club-mailbox.md)) | `notify.yildizskylab.com` ([ADR 0090](adr/0090-product-hostnames-are-english-proper-names-stay-old-names-are-deleted.md)) |
| [`skymail-backend`](https://github.com/skylab-kulubu/skymail-backend), [`skymail-frontend`](https://github.com/skylab-kulubu/skymail-frontend) | SkyMail: YK'nın kulüp adresleri ve ortak `info@` kutusu ([ADR 0100](adr/0100-skymail-gives-yk-members-a-club-address-as-an-alias-of-info-and-runs-as-its-own-product.md)) | `mail.yildizskylab.com` |
| [`skylcn-ui`](https://github.com/skylab-kulubu/skylcn-ui) | Paylaşılan tasarım sistemi; hazırlanıyor ([ADR 0055](adr/0055-skylcn-ui-is-the-shared-design-system.md)) | Paket (`@skylab-kulubu/skylcn-ui`, henüz yayımlanmadı) |
| [`inscribed-auth`](https://github.com/skylab-kulubu/inscribed-auth) | Paylaşılan kimlik doğrulama SDK'sı | Paket (`@skylab-kulubu/inscribed-auth`) |
| [`skylab-assets`](https://github.com/skylab-kulubu/skylab-assets) | Resmî logo ve marka varlıkları | Varlık deposu |
| [`dis-izleme`](https://github.com/skylab-kulubu/dis-izleme) | Sunucu dışından denetim, durum sayfası, olay ve bakım duyurusu | `status.yildizskylab.com` |

Her deponun kurulumu, hızlı başlangıcı ve ayarları kendi README'sindedir;
bağlantılar [ana README'nin Servisler tablosunda](../README.md#servisler).
Keycloak eklentileri (SPI'lar) ayrı bir depoda değil, `e-skylab-keycloak`
deposunun `spi/` klasöründedir.

## Bağımsız veya bitişik ürünler

Bu depolar platform kataloğunda görünür, fakat ana servis ağacının parçası
sayılmaz. Kendi yaşam döngülerini korurlar.

| Depo | Konum |
| --- | --- |
| [`arge`](https://github.com/skylab-kulubu/arge) | AR-GE web yüzeyi |
| [`skylab-yildizjam`](https://github.com/skylab-kulubu/skylab-yildizjam) | YıldızJam etkinlik sitesi |
| [`yildizplace-backend`](https://github.com/skylab-kulubu/yildizplace-backend) | YıldızPlace API'si |
| [`yildizplace-frontend`](https://github.com/skylab-kulubu/yildizplace-frontend) | YıldızPlace arayüzü* |
| [`ytuguessr`](https://github.com/skylab-kulubu/ytuguessr) | Guessr etkinlik uygulaması |
| [`artlab-site`](https://github.com/skylab-kulubu/artlab-site) | ARTLAB etkinlik sitesi |

\* Org içindeki depo tek commit'lik bir şablon; gerçek YıldızPlace arayüzü şu an
org dışında [`egehanavcu/rplace-frontend`](https://github.com/egehanavcu/rplace-frontend)
deposunda çalışıyor, org'a transferi istendi.

## Eski veya yerine yenisi gelen depolar

| Depo / bileşen | Durum | Yerine geçen sınır |
| --- | --- | --- |
| `e-skylab` içindeki `keycloak/` | Taşındı | `e-skylab-keycloak` |
| `e-skylab` içindeki Eureka ve Gateway | Kullanılmıyor | Açık servis adresleri ve ters vekil |
| `e-skylab` içindeki LDAP | Kullanılmıyor | Keycloak grup ve kullanıcı modeli |
| [`super-skylab`](https://github.com/skylab-kulubu/super-skylab) | Arşivlendi | `core-backend` ve ayrık servisler |
| [`skyl-app-backend`](https://github.com/skylab-kulubu/skyl-app-backend) | Arşivlendi | `core-backend` içine taşındı |
| [`skyl-app-frontend`](https://github.com/skylab-kulubu/skyl-app-frontend) | Arşivlendi | `core-backend` içine taşındı |
| [`skyticket-backend`](https://github.com/skylab-kulubu/skyticket-backend) | Arşivlendi | Bilet alanı `core-backend` içinde |
| [`superadmin`](https://github.com/skylab-kulubu/superadmin) | Arşivlendi | `core-frontend` |
| [`cms-backend`](https://github.com/skylab-kulubu/cms-backend) | Arşivlendi; 2026-09-28'de inscribed'a geçildi | inscribed ([ADR 0056](adr/0056-cms-is-stock-inscribed-cms-backend-is-retired.md)) |
| [`components`](https://github.com/skylab-kulubu/components) | Arşivlendi | `skylcn-ui` |
| [`oda-skyl-app`](https://github.com/skylab-kulubu/oda-skyl-app) | Arşivlendi | Bağımsız ürün değildi, tek günlük deneme |

Bir depo yeniden etkinleştirilecekse önce bu tablo ve ilgili ADR güncellenir;
aynı alan için ikinci bir doğruluk kaynağı oluşturulmaz.

## Kullanılmayan imajlar

GHCR'de `ghcr.io/skylab-kulubu/` altında duran bu imajlar yeni kurulumda
kullanılmaz; yayın ve kurulum belgeleri onlara başvurmaz. Silinmez,
görünürlüğü kapatılır ve "eski" olarak kalır.

| İmaj | Neydi | Yerine |
| --- | --- | --- |
| `cms-backend` | Eski CMS API'si | inscribed; 2026-09-28'de geçildi ([ADR 0056](adr/0056-cms-is-stock-inscribed-cms-backend-is-retired.md)) |
| `e-skylab-eureka` | Java dönemi servis keşfi | Açık servis adresleri ve Traefik ([ADR 0004](adr/0004-dokploy-traefik.md)); 2026-09 Java → Go geçişinde kaldırıldı |
| `e-skylab-gateway` | Java dönemi API geçidi | Aynı |
| `superadmin` | Eski yönetim paneli | `core-frontend`; 2026-09-27'de geçildi |
| `super-skylab` | Eski Java monoliti | `core-backend` ([ADR 0007](adr/0007-single-prod-cutover.md), [ADR 0012](adr/0012-greenfield-admin-and-core.md)) |
| `dotnet-backend` | Forms API'sinin eski imaj adı: GHCR paketi `forms-backend` deposuna bağlı, `v2.0.0`–`v3.0.0` sürümleri 2026-05-30 ile 2026-08-20 arasında basıldı; 2026-08-21'de depo iş akışı imaj adını `forms-backend` yaptı | `forms-backend` |

### Arşivlenen diğer depolar

2026-09 temizliğinde, yukarıdaki platform kataloğunun hiç parçası olmamış
eğitim, yarışma ve dönemsel etkinlik depoları da arşivlendi:

| Depo | Not |
| --- | --- |
| [`yildizskylab`](https://github.com/skylab-kulubu/yildizskylab) | 2022 düz HTML kulüp sitesi → `skylab-site` |
| [`yildizskylab.github.io`](https://github.com/skylab-kulubu/yildizskylab.github.io) | 2023 kulüp sitesi → `skylab-site` |
| [`yildizskylab_frontend`](https://github.com/skylab-kulubu/yildizskylab_frontend) | CRA → `skylab-site` |
| [`yildizskylab-public-nextjs`](https://github.com/skylab-kulubu/yildizskylab-public-nextjs) | Next 13 → `skylab-site` |
| [`yildizskylab-public-reactjs`](https://github.com/skylab-kulubu/yildizskylab-public-reactjs) | CRA → `skylab-site` |
| [`yildizskylab-panel-frontend`](https://github.com/skylab-kulubu/yildizskylab-panel-frontend) | Eski panel → `core-frontend` |
| [`yildizskylab-admin-panel`](https://github.com/skylab-kulubu/yildizskylab-admin-panel) | CRA panel → `core-frontend` |
| [`super-admin`](https://github.com/skylab-kulubu/super-admin) | 2025 panel taslağı → `core-frontend` |
| [`YildizSkyLabBackend`](https://github.com/skylab-kulubu/YildizSkyLabBackend) | Go backend → `core-backend` |
| [`skyticket`](https://github.com/skylab-kulubu/skyticket) | → `core-backend` |
| [`skyl-app-old-repository-2023`](https://github.com/skylab-kulubu/skyl-app-old-repository-2023) | → `core-backend` |
| [`skyform`](https://github.com/skylab-kulubu/skyform) | Java → `forms-backend` |
| [`skyform-frontend`](https://github.com/skylab-kulubu/skyform-frontend) | Tek commit'lik şablon → `forms-frontend` |
| [`skyjam`](https://github.com/skylab-kulubu/skyjam) | → `skylab-yildizjam` |
| [`artlab`](https://github.com/skylab-kulubu/artlab) | → `artlab-site` |
| [`Artlab-skylab`](https://github.com/skylab-kulubu/Artlab-skylab) | → `artlab-site` |
| [`artlab-yeni`](https://github.com/skylab-kulubu/artlab-yeni) | → `artlab-site` |
| [`agc`](https://github.com/skylab-kulubu/agc) | → `agc-website-new` |
| [`skylite`](https://github.com/skylab-kulubu/skylite) | Skylite bitti |
| [`skylab-skylite`](https://github.com/skylab-kulubu/skylab-skylite) | Skylite bitti |
| [`skydays`](https://github.com/skylab-kulubu/skydays) | 2022 SkyDays, içinde AGC sayfası var |
| [`maintenance`](https://github.com/skylab-kulubu/maintenance) | Eski bakım sayfası |
| [`mail-sender`](https://github.com/skylab-kulubu/mail-sender) | → `skynotify-backend` (SkyNotify) |
| [`bulk-mail-sender`](https://github.com/skylab-kulubu/bulk-mail-sender) | → `skynotify-backend` (SkyNotify) |
| [`skydays-2025`](https://github.com/skylab-kulubu/skydays-2025) | 2025 etkinlik sitesi |
| [`skydays-2024`](https://github.com/skylab-kulubu/skydays-2024) | 2024 etkinlik sitesi |
| [`skydays-2023`](https://github.com/skylab-kulubu/skydays-2023) | 2023 etkinlik sitesi |
| [`yilbasi-26`](https://github.com/skylab-kulubu/yilbasi-26) | Yılbaşı weblab projesi |
| [`gecekodu-backend`](https://github.com/skylab-kulubu/gecekodu-backend) | Gece Kodu (Java) |
| [`gecekodu-backend-old`](https://github.com/skylab-kulubu/gecekodu-backend-old) | Gece Kodu (.NET) |
| [`gecekodu-frontend`](https://github.com/skylab-kulubu/gecekodu-frontend) | Gece Kodu arayüzü |
| [`yildizlar-yarisiyor`](https://github.com/skylab-kulubu/yildizlar-yarisiyor) | YTÜMK için |
| [`stand-site`](https://github.com/skylab-kulubu/stand-site) | Stand sitesi |
| [`weblab-project-management`](https://github.com/skylab-kulubu/weblab-project-management) | İki haftada bırakılmış |
| [`Skylab-Coders-Backend`](https://github.com/skylab-kulubu/Skylab-Coders-Backend) | Tek commit |
| [`Skylab-Coders-Mobile`](https://github.com/skylab-kulubu/Skylab-Coders-Mobile) | İki günde bırakılmış |
| [`bizbize-backend`](https://github.com/skylab-kulubu/bizbize-backend) | Sadece README |
| [`gecekodu`](https://github.com/skylab-kulubu/gecekodu) | Tek dosya |
| [`skyflix`](https://github.com/skylab-kulubu/skyflix) | Express denemesi |
| [`microsoft_forms_bot`](https://github.com/skylab-kulubu/microsoft_forms_bot) | Gece Kodu form betiği |
| [`skylab-bootcamp2024-web101`](https://github.com/skylab-kulubu/skylab-bootcamp2024-web101) | Bootcamp |
| [`webcookies`](https://github.com/skylab-kulubu/webcookies) | Cookies ekibi görevleri |
| [`WEBLAB-TEST-TOOLS`](https://github.com/skylab-kulubu/WEBLAB-TEST-TOOLS) | Eğitim |
| [`FlexBox-Using`](https://github.com/skylab-kulubu/FlexBox-Using) | Eğitim |
| [`React-ile-Front-End`](https://github.com/skylab-kulubu/React-ile-Front-End) | Akademi dersi |
