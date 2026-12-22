<div align="center">
  <a href="https://yildizskylab.com">
    <img src="https://raw.githubusercontent.com/skylab-kulubu/skylab-assets/main/logos/skylab/skylab-colored.svg" alt="SKY LAB Logo" width="120" />
  </a>

  <h1>SKY LAB Platform Merkezi</h1>

  <p>
    Yıldız Teknik Üniversitesi SKY LAB kulüp platformunun ana kapısı:<br />
    mimari, depo kataloğu, ortak alan dili, kararlar ve kurulum.
  </p>

  <p>
    <img src="https://img.shields.io/badge/Platform-Mimarisi-003694?style=for-the-badge" alt="Platform Mimarisi" />
    <img src="https://img.shields.io/badge/Ana_Kaynak-Dokümantasyon-ffffff?style=for-the-badge&labelColor=003694" alt="Ana Dokümantasyon Kaynağı" />
  </p>
</div>

---

SKY LAB platformuna buradan girilir. Hangi ürünün ne yaptığı, verinin kimde
durduğu, servislerin nasıl konuştuğu, bir kararın neden alındığı ve platformun
nasıl kurulduğu bu depoda yazar. Kod, test, sürüm ve dağıtım her ürünün kendi
deposundadır; bu depo ürünler arasındaki ortak sözleşmeyi tutar.

## Nereden başlamalı

| Aradığın | Yeri |
| --- | --- |
| Hangi depo ne yapar, kimin sorumluluğunda | [Depo kataloğu](docs/repositories.md) |
| Sistem sınırları, kimlik, veri, dağıtım | [Platform mimarisi](docs/architecture.md) |
| Bir kavramın platformdaki tek anlamı | [Ortak alan dili](CONTEXT.md) |
| Bir kararın gerekçesi | [Mimari kararlar (ADR)](docs/adr/README.md) |
| Servisler arası olaylar ve sözleşmeleri | [Olay kataloğu](docs/events/README.md) |
| HTTP API'leri | [API kataloğu](docs/api/README.md); belge sayfası `api.yildizskylab.com` kökünde ([ADR 0102](docs/adr/0102-the-api-reference-lives-at-the-api-root-and-each-service-serves-its-own-openapi-document.md)) |
| Yönetim panelinin kapsamı ve bilinen eksikleri | [Admin panel boşluk raporu](docs/admin-panel-gap-report.md) |
| Platformu kendi bilgisayarında kurmak | [Hızlı kurulum](deploy/quickstart/README.md) |
| Katkı vermek, ADR yazmak | [Katkı rehberi](CONTRIBUTING.md) |
| Güvenlik açığı bildirmek | [Kuruluşun güvenlik politikası](https://github.com/skylab-kulubu/.github/blob/main/SECURITY.md) |
| Servislerin şu anki durumu | [status.yildizskylab.com](https://status.yildizskylab.com) |

## SKY LAB nedir

SKY LAB, Yıldız Teknik Üniversitesi'nin bilgisayar bilimleri kulübüdür
(2018'den beri). Siber güvenlikten yapay zekâya, oyun geliştirmeden gömülü
sistemlere kadar sekiz Ar-Ge ekibiyle proje üretir; eğitim, yarışma ve etkinlik
düzenler.

SKY LAB platformu kulübün kendi dijital altyapısıdır. Kullananlar:

- **Üyeler:** tek hesap, hesap merkezi, SkyPass, bilet ve sertifikalar,
  bildirim tercihleri.
- **Ekip liderleri ve yönetim (YK, DK):** yönetim paneli; ekip, etkinlik,
  kapı, yoklama, haber ve posta onayı.
- **Etkinlik katılımcıları ve misafirler:** başvuru, bilet, kapıda giriş,
  sertifika doğrulama.
- **Geliştiriciler:** platformu geliştiren WebLab ve katkı veren herkes; bu
  depo onların başlangıç noktasıdır.

## Platformun amacı

Kulübün dijital işini tek kimlik ve tek kayıt sistemi üzerinde toplamak. Bir
kişinin hesabı, ekip üyeliği, etkinlik kaydı, bileti, yoklaması, sertifikası ve
aldığı postalar aynı yetki modeline uyar ve aynı yerden yönetilir. Platform,
birbirinden kopuk eski sistemlerin (Java monoliti, ayrı bilet ve form
uygulamaları, LDAP) yerini aldı. Ürünler ayrı depolarda, ayrı hızlarda gelişir;
aralarındaki sınır bu depodaki kararlarla çizilir.

## İlkeler

1. **Tek kimlik: e-skylab.** Her uygulama `e.yildizskylab.com`'daki Keycloak
   ile giriş yapar; hiçbir ürün kendi kullanıcı dizinini tutmaz. Kişinin
   kendi hesabıyla ilgili her işlem hesap merkezindedir
   ([ADR 0003](docs/adr/0003-keycloak-groups-not-ldap.md),
   [0008](docs/adr/0008-jit-local-users.md),
   [0043](docs/adr/0043-account-center-owns-every-self-service-action-keycloak-extended-by-spi.md)).
2. **core yönetir.** core kulübün kayıt sistemi ve servisler arası
   koordinasyonun orkestratörüdür. Alan servisleri (Forms, inscribed, SkyMail)
   core'u bilmez; core onları bilir
   ([ADR 0071](docs/adr/0071-cross-service-events-go-through-rabbitmq-and-core-orchestrates.md)).
3. **Yetki Microsoft modelindedir.** Uygulama geneli izinler client rolüdür,
   ekip izinleri grup yolundan gelir; roller yalnız gruplar üzerinden verilir
   ([ADR 0059](docs/adr/0059-authorization-follows-the-microsoft-model.md),
   [0076](docs/adr/0076-permissions-come-only-from-groups-and-the-console-uses-separate-master-accounts.md)).
4. **Servisler arası uçlar normal `/v1` uçlarıdır.** Onları çağıran servis
   hesabının client rolü (uygulama izni) korur; `/internal` yolu açılmaz
   ([ADR 0101](docs/adr/0101-service-to-service-endpoints-are-public-v1-routes-guarded-by-application-permissions.md)).
5. **Olaylar RabbitMQ'dan, komutlar HTTP'den geçer.** Yayıncı "şu oldu" der ve
   tüketiciyi bilmez; sonucu beklenen istekler (posta gönderimi, hesap silme)
   HTTP komutudur
   ([ADR 0071](docs/adr/0071-cross-service-events-go-through-rabbitmq-and-core-orchestrates.md)).
6. **Sırlar OpenBao'dadır.** Servisler değeri değil, değere giden referansı
   tutar; sırlar düzenli döner
   ([ADR 0049](docs/adr/0049-secrets-live-in-openbao-and-services-hold-references.md),
   [0050](docs/adr/0050-secrets-rotate-nightly-and-database-logins-alternate.md)).
7. **Dağıtım Dokploy'dadır; imaj bir kez derlenir.** Dokploy imajı GHCR'den
   çeker, sunucuda derleme yapılmaz. main kendiliğinden sandbox'a gider,
   production aynı ağacın imajını terfi ettirir
   ([ADR 0028](docs/adr/0028-dokploy-pulls-ghcr-platform-postgres.md),
   [0089](docs/adr/0089-main-goes-to-sandbox-production-promotes-the-same-tree-from-a-squashed-branch.md)).
8. **Veri paylaşılmaz.** Her servis kendi veritabanını ve göçlerini yönetir,
   başkasının tablosuna yazmaz; kalıcı kayıtlar silinmez, arşivlenir
   ([ADR 0002](docs/adr/0002-single-postgres-instance.md),
   [0042](docs/adr/0042-durable-domain-records-are-archived-not-deleted.md)).
9. **Kararlar yazılıdır.** Birden fazla ürünü etkileyen her karar bir ADR'dir ve
   sektör uygulamasıyla karşılaştırılır; sapmalar adıyla yazılır.

## Sistem haritası

```mermaid
flowchart LR
  kisi(["Üye, yönetici, misafir"])

  subgraph istemciler["İstemciler"]
    site["Kulüp sitesi"]
    app["sky-app"]
    my["Hesap merkezi"]
    panel["Yönetim paneli"]
    formsui["Forms arayüzü"]
    notifyui["SkyNotify konsolu"]
    mailui["SkyMail"]
  end

  kc["e-skylab<br/>(Keycloak)"]
  core["core<br/>kayıt sistemi ve orkestratör"]
  mq[("RabbitMQ")]
  notify["SkyNotify<br/>bildirim ve posta"]
  forms["Forms API"]
  cms["inscribed<br/>(CMS)"]
  skymail["SkyMail API"]
  m365[("Microsoft 365")]

  kisi --> istemciler
  istemciler -. "giriş, token" .-> kc
  istemciler -->|"/v1"| core
  formsui --> forms
  notifyui --> notify
  mailui --> skymail
  site --> cms

  kc -->|"keycloak.events"| mq
  forms -->|"forms.events"| mq
  core -->|"core.events"| mq
  mq -->|"olaylar"| core

  core -->|"komut: posta, bildirim"| notify
  core -->|"haber yayını"| cms
  kc -->|"sistem postası"| notify
  forms -->|"kendi postası"| notify
  notify --> m365
  skymail --> m365
```

- Düz oklar HTTP çağrısıdır; her çağrı bir Keycloak token'ı taşır (kişinin ya
  da servis hesabının).
- Olaylar RabbitMQ'da her yayıncının kendi exchange'inden geçer. Olay türleri,
  kuyruklar ve sözleşmeler [olay kataloğundadır](docs/events/README.md).
- Hesap silme gibi platform çapındaki işleri core yürütür ve öbür servislere
  HTTP komutu gönderir
  ([ADR 0051](docs/adr/0051-core-orchestrates-cross-service-erasure.md)).
- Ayrıntılı sınırlar: [docs/architecture.md](docs/architecture.md).

## Servisler

| Ürün | Ne yapar | Adres | Depo | Kurulum | Sorumlu |
| --- | --- | --- | --- | --- | --- |
| e-skylab (giriş) | Tek kimlik: giriş, kayıt, oturum, gruplar, istemci rolleri; Keycloak ve SKY LAB eklentileri (SPI'lar aynı depoda, `spi/` altında) | `e.yildizskylab.com` | [`e-skylab-keycloak`](https://github.com/skylab-kulubu/e-skylab-keycloak) | [README](https://github.com/skylab-kulubu/e-skylab-keycloak#readme) | Platform |
| Hesap merkezi | Kişinin kendi hesabı: e-posta, parola, geçiş anahtarı, oturumlar, profil, hesap silme | `my.yildizskylab.com` | [`account-center`](https://github.com/skylab-kulubu/account-center) | [README](https://github.com/skylab-kulubu/account-center#readme) | Platform |
| core | Kulübün kayıt sistemi: üyeler, ekipler, etkinlik, bilet, yoklama, sertifika, SkyPass, medya, kısa link, haber iş akışı | `api.yildizskylab.com` | [`core-backend`](https://github.com/skylab-kulubu/core-backend) | [README](https://github.com/skylab-kulubu/core-backend#readme) | Platform |
| Yönetim paneli | Ekip, etkinlik, kapı ve kulüp yönetimi arayüzü | `admin.yildizskylab.com` | [`core-frontend`](https://github.com/skylab-kulubu/core-frontend) | [README](https://github.com/skylab-kulubu/core-frontend#readme) | Arayüz |
| SkyNotify | Bildirim ve posta: şablon, liste, onay, gönderim, tercihler | `notify.yildizskylab.com` | [`skynotify-backend`](https://github.com/skylab-kulubu/skynotify-backend), [`skynotify-frontend`](https://github.com/skylab-kulubu/skynotify-frontend) | [backend](https://github.com/skylab-kulubu/skynotify-backend#readme), [frontend](https://github.com/skylab-kulubu/skynotify-frontend#readme) | Platform |
| SkyMail | YK'nın kulüp adresleri ve ortak `info@` kutusu | `mail.yildizskylab.com` | [`skymail-backend`](https://github.com/skylab-kulubu/skymail-backend), [`skymail-frontend`](https://github.com/skylab-kulubu/skymail-frontend) | [backend](https://github.com/skylab-kulubu/skymail-backend#readme), [frontend](https://github.com/skylab-kulubu/skymail-frontend#readme) | Platform |
| Forms | Form oluşturma, doldurma, yanıtlar; etkinlik formları | `forms.yildizskylab.com` | [`forms-backend`](https://github.com/skylab-kulubu/forms-backend), [`forms-frontend`](https://github.com/skylab-kulubu/forms-frontend) | [backend](https://github.com/skylab-kulubu/forms-backend#readme), [frontend](https://github.com/skylab-kulubu/forms-frontend#readme) | Forms ve CMS |
| CMS (inscribed) | Site içeriği; haber ve duyurunun yayımlanmış hâli | `api.yildizskylab.com` altında | Kulüp dışında bakılan stok imaj ([ADR 0056](docs/adr/0056-cms-is-stock-inscribed-cms-backend-is-retired.md)) | — | Forms ve CMS |
| Kulüp sitesi | Genel site ve sertifika doğrulama sayfaları | `yildizskylab.com` | [`skylab-site`](https://github.com/skylab-kulubu/skylab-site) | [README](https://github.com/skylab-kulubu/skylab-site#readme) | Arayüz |
| sky-app | Üye ve görevli mobil uygulaması | iOS, Android | [`sky-app`](https://github.com/skylab-kulubu/sky-app) | [README](https://github.com/skylab-kulubu/sky-app#readme) | MobiLab |
| Durum sayfası | Sunucu dışından denetim, olay ve bakım duyurusu | `status.yildizskylab.com` | [`dis-izleme`](https://github.com/skylab-kulubu/dis-izleme) | [README](https://github.com/skylab-kulubu/dis-izleme#readme) | Platform |
| skylcn-ui | Web ürünlerinin ortak tasarım sistemi | npm paketi | [`skylcn-ui`](https://github.com/skylab-kulubu/skylcn-ui) | [README](https://github.com/skylab-kulubu/skylcn-ui#readme) | Arayüz |

**Kurulum** sütunu ürünün kendi README'sine, hızlı başlangıcına ve ayarlarına gider. **Sorumlu** sütunu kişiyi değil rolü gösterir. *Platform*: kimlik, core,
iletişim ürünleri ve altyapı (WebLab). *Arayüz*: yönetim paneli, kulüp sitesi ve
tasarım sisteminin arayüz ve tasarım kararları. *Forms ve CMS*: Forms'un ve
inscribed'ın ürün sahibi; bu ürünlerdeki değişiklik önce ona sorulur.
*MobiLab*: mobil ekip; platform ona yalnız sözleşme verir. Etkinlik
uygulamaları, bağımsız ürünler ve eski depolar
[depo kataloğundadır](docs/repositories.md).

## Platformu kur

Bütün platform (Keycloak, core, hesap merkezi, SkyNotify, SkyMail, CMS ve
altyapısı) GHCR'deki hazır imajlarla tek komutla yerelde kalkar:

```bash
git clone https://github.com/skylab-kulubu/e-skylab.git && cd e-skylab
bash scripts/quickstart-secrets.sh
cd deploy/quickstart && docker compose up -d
```

| Adres | Ne |
| --- | --- |
| <https://my.localhost> | Hesap merkezi |
| <https://e.localhost> | Giriş (Keycloak) |
| <https://notify.localhost> | SkyNotify konsolu |
| <https://mail.localhost> | SkyMail |
| <https://api.localhost> | core, SkyNotify ve CMS API'leri |
| <https://mailpit.localhost> | Sahte posta kutusu: yerelde gönderilen her posta |

Demo kullanıcılar `demo-yonetici` ve `demo-uye`; parolalar
`deploy/quickstart/.env`'de. Bu kurulum **yalnız yerel demodur**: sırlar düz
dosyada durur, sertifikalar bu bilgisayara özel bir CA'dan gelir, gerçek posta
gitmez. Yerel CA'yı tarayıcıya tanıtma, yönetim paneli profili ve yerelde
çalışmayanlar (YTÜ ile giriş, gerçek posta, medya yükleme):
[deploy/quickstart/README.md](deploy/quickstart/README.md).

**Sürüm seçimi.** Ürünler her yayında bir SemVer sürümü (`vX.Y.Z`) ve GitHub
Release çıkarır ([ADR 0103](docs/adr/0103-products-are-versioned-with-semver-and-a-release-tags-the-image-built-once-on-main.md)). Kendi kurulumunda sabit bir `vX.Y.Z` seç (önerilen;
`.env`'de `QS_TAG_*`); `latest`, sürüm yayımlayan üründe son kararlı yayındır.
`production` ve `sandbox` platformun kendi ortamlarının işaretçileridir, dış
kurulum için önerilmez. Ürünlerin ilk sürümleri çıkana kadar hızlı kurulum
production'da koşan imajları çeker (`production`; SkyMail'de `latest`).

## Production'a kurulum

SKY LAB'in kendi kurulumunun biçimi; sunucu adresleri ve ayarları bu depoda
yoktur.

- **Sunucu ve kenar.** Ürünler kulübün sunucusunda Dokploy ile çalışır.
  Herkese açık trafik Dokploy'un Traefik'inden girer; TLS sertifikaları otomatik
  alınır. Servisler birbirine iç ağdan, servis adıyla gider
  ([ADR 0004](docs/adr/0004-dokploy-traefik.md),
  [0016](docs/adr/0016-ingress-vs-internal-dns.md)).
- **İki ortam.** sandbox (`sandbox-<ad>.yildizskylab.com`) ve production;
  veritabanları, RabbitMQ ve sırlar ortam başına ayrıdır.
- **Veri servisleri.** Tek PostgreSQL içinde uygulama başına veritabanı, tek
  Redis içinde mantıksal veritabanları, ortam başına tek düğümlü RabbitMQ.
  Veri servisleri yalnız onları kullanan uygulamalarla paylaştıkları özel
  ağlardadır ([ADR 0002](docs/adr/0002-single-postgres-instance.md),
  [0015](docs/adr/0015-single-redis-instance.md),
  [0061](docs/adr/0061-data-services-live-on-private-networks.md)).
- **Sırlar.** Uygulama ortamlarında değer değil, OpenBao referansı durur;
  Dokploy değeri dağıtım anında okur
  ([ADR 0049](docs/adr/0049-secrets-live-in-openbao-and-services-hold-references.md)).
- **Kimlik ayarı.** Realm, istemciler, roller ve gruplar e-skylab-keycloak'taki
  uzlaştırıcıyla koddan kurulur; Keycloak konsolu ayar ve acil durum içindir
  ([ADR 0079](docs/adr/0079-the-keycloak-console-is-for-settings-and-emergencies-and-its-changes-reach-cores-audit.md)).
- **Yayın.** İş PR'la main'e girer ve kendiliğinden sandbox'a gider. production'a
  main'in ağacı squash'lı tek commit olarak geçer ve aynı imaj terfi eder;
  yeniden derlenmez. Geri dönüş önceki imajladır
  ([ADR 0089](docs/adr/0089-main-goes-to-sandbox-production-promotes-the-same-tree-from-a-squashed-branch.md)).
- **İzleme.** Sunucu dışından bakan denetim ve herkese açık
  [durum sayfası](https://status.yildizskylab.com).

Aynı ürünleri kendi sunucusunda çalıştırmak isteyen için başlangıç noktası
[hızlı kurulumdaki](deploy/quickstart/README.md) compose dosyasıdır; production'da
sırlar bir sır yöneticisine, yerel CA yerine gerçek sertifikalara ve demo
realm'i yerine kendi realm ayarına geçilir.

## Bu depoya ne girer?

- Birden fazla ürünü etkileyen mimari kararlar (ADR).
- Ürün ve depo sahipliği, yaşam döngüsü bilgisi.
- Ortak alan dili ve servisler arası HTTP, kimlik ve olay sözleşmelerinin
  dizini.
- Platformun yerel kurulumu (`deploy/quickstart`) ve bu depodaki belgelerin,
  olay ve OpenAPI sözleşmelerinin denetimleri.
- `api.yildizskylab.com` kökündeki API belge sayfası (`apps/api-docs`,
  [ADR 0102](docs/adr/0102-the-api-reference-lives-at-the-api-root-and-each-service-serves-its-own-openapi-document.md)).
- Platform çapında geçiş planları ve inceleme raporları.

Uygulama kodu, gizli bilgi, ortama özel ayar ve tek bir servise ait çalıştırma
kılavuzu bu depoya girmez; o servisin deposuna girer. Tek istisna API belge
sayfasının statik imajıdır ([ADR 0102](docs/adr/0102-the-api-reference-lives-at-the-api-root-and-each-service-serves-its-own-openapi-document.md)).

## Kullanılmayan imajlar

Java dönemi servislerinin ve yerine yenisi gelen ürünlerin GHCR imajları yeni
kurulumda kullanılmaz. Liste ve yerine geçenler:
[docs/repositories.md](docs/repositories.md#kullanılmayan-imajlar).

## Eski monorepo

Keycloak kaynakları geçmişi korunarak
[`e-skylab-keycloak`](https://github.com/skylab-kulubu/e-skylab-keycloak)
deposuna taşındı. Artık kullanılmayan Eureka, Gateway, LDAP, OPA ve eski Java
servisleri ana daldan kaldırıldı. Taşıma öncesi ağaç
`legacy/e-skylab-monolith-2026-09-20` etiketinde salt okunur referans olarak
durur ([ADR 0054](docs/adr/0054-split-keycloak-and-convert-e-skylab-to-platform-hub.md)).

## Katkı, güvenlik ve lisans

- **Katkı:** ADR yazımı, dil ve commit kuralları
  [CONTRIBUTING.md](CONTRIBUTING.md)'de.
- **Güvenlik:** açıkları herkese açık issue'da değil, kuruluşun
  [güvenlik politikasındaki](https://github.com/skylab-kulubu/.github/blob/main/SECURITY.md) yoldan bildir: deponun Security
  sekmesinde "Report a vulnerability", yedek olarak `info@yildizskylab.com`.
- **Lisans:** MIT, bkz. [LICENSE](LICENSE). Ürün depolarının lisansı kendi
  depolarında yazar.

## Katkıda bulunanlar

Bu merkezin içeriğine katkı veren kişiler GitHub geçmişinden otomatik olarak
listelenir.

<a href="https://github.com/skylab-kulubu/e-skylab/graphs/contributors">
  <img src="https://contrib.rocks/image?repo=skylab-kulubu/e-skylab" alt="Katkıda bulunanlar" />
</a>

## Geliştiren ekip

<div align="center">
  <p>SKY LAB dijital ürünleri, kulüp ekiplerinin geri bildirimleriyle <strong>WebLab</strong> tarafından geliştirilmektedir.</p>
  <a href="https://github.com/skylab-kulubu">
    <img src="https://raw.githubusercontent.com/skylab-kulubu/skylab-assets/main/logos/arge/weblab/weblab-colored.svg" alt="SKY LAB WebLab" width="150" />
  </a>
</div>
