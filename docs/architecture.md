# Platform architecture

Platformun sınırları ve ilkeleri. Ürünlerin listesi ve sahipleri
[depo kataloğunda](repositories.md), kararların gerekçesi
[ADR'lerde](adr/README.md), kavramlar [ortak alan dilinde](../CONTEXT.md).

## İlkeler

1. **Her ürün kendi deposunda yaşar.** Derleme, test, sürüm ve dağıtım o depoda
   tanımlanır.
2. **Keycloak kimliğin kaynağıdır.** Uygulamalar ayrı kullanıcı dizinleri veya
   LDAP tabanlı ikinci bir üyelik modeli kurmaz ([ADR 0003](adr/0003-keycloak-groups-not-ldap.md), [ADR 0008](adr/0008-jit-local-users.md)).
3. **Core kulüp alanının kaynağı ve orkestratördür.** Etkinlik, bilet, katılım,
   sertifika, SkyPass, ekip ve kulüp profilinin uygulama verileri Core'da
   tutulur. Servisler arası koordinasyonu Core yürütür; alan servisleri Core'u
   bilmez ([ADR 0071](adr/0071-cross-service-events-go-through-rabbitmq-and-core-orchestrates.md)).
4. **Yetki Microsoft modelindedir.** Uygulama geneli izinler client rolü, ekip
   izinleri grup yoludur; roller yalnız gruplar üzerinden verilir ([ADR 0059](adr/0059-authorization-follows-the-microsoft-model.md),
   [ADR 0076](adr/0076-permissions-come-only-from-groups-and-the-console-uses-separate-master-accounts.md)).
5. **Servisler açık sınırlarla konuşur.** Eureka veya merkezi Spring Gateway
   yoktur. Dış yönlendirme ters vekil üzerinden yürür. Sonucu beklenen istekler
   belgelenmiş `/v1` HTTP uçlarıdır; servisler arası uç servis hesabının client
   rolüyle korunur ([ADR 0101](adr/0101-service-to-service-endpoints-are-public-v1-routes-guarded-by-application-permissions.md)). Olup biten bir şeyin haberi RabbitMQ olayıdır
   ([ADR 0071](adr/0071-cross-service-events-go-through-rabbitmq-and-core-orchestrates.md)).
6. **Veri sahipliği paylaşılmaz.** Her servis kendi şemasını ve geçişlerini
   yönetir; başka bir servisin tablolarına doğrudan yazmaz.
7. **Silme geri alınabilir olmalıdır.** Ürün verilerinde varsayılan yaklaşım
   arşivleme ve denetlenebilir yaşam döngüsüdür ([ADR 0042](adr/0042-durable-domain-records-are-archived-not-deleted.md)). Güvenlik, saklama
   süresi veya gizlilik nedeniyle fiziksel silme gerekiyorsa ürün deposunda
   açıkça belgelenir.
8. **Sırlar kodda ve ortam ayarında durmaz.** Değerler OpenBao'dadır; ortam
   ayarında referans durur ([ADR 0049](adr/0049-secrets-live-in-openbao-and-services-hold-references.md)).

## Sınırlar

| Alan | Kaynak | Tüketiciler |
| --- | --- | --- |
| Kimlik, oturum, grup ve istemci rolleri | `e-skylab-keycloak` | Tüm giriş yapan uygulamalar |
| Etkinlik, kullanıcı gölgesi, ekip, bilet, katılım, sertifika, SkyPass, medya, kısa link | `core-backend` | Yönetim paneli, mobil, siteler, hesap merkezi ve bağlı servisler |
| Genel site içeriği; haber ve duyurunun yayımlanmış hâli | inscribed ([ADR 0056](adr/0056-cms-is-stock-inscribed-cms-backend-is-retired.md), [ADR 0099](adr/0099-news-is-written-and-approved-in-core-and-core-alone-publishes-it-to-inscribed.md)) | `skylab-site`, öbür siteler; yayına yalnız Core yazar |
| Formlar ve yanıtlar | `forms-backend` | `forms-frontend`; Core olayları tüketir |
| Bildirim ve posta: şablon, liste, onay ve gönderim (SkyNotify) | `skynotify-backend` | `skynotify-frontend`, gönderim komutu veren servisler |
| Kulüp adresleri ve ortak `info@` kutusu (SkyMail, [ADR 0100](adr/0100-skymail-gives-yk-members-a-club-address-as-an-alias-of-info-and-runs-as-its-own-product.md)) | `skymail-backend` | `skymail-frontend` |
| Kullanıcı self-servis işlemleri | `account-center` BFF | Tarayıcı; arkada Keycloak ve Core sözleşmeleri |

## Kimlik akışı

- `e.yildizskylab.com` üzerinde Keycloak çalışır.
- Login teması, SPI'lar (`spi/`), realm uzlaştırma betikleri ve Keycloak imajı
  yalnızca `e-skylab-keycloak` deposundadır. Realm ayarı koddan uzlaştırılır; konsol
  ayar ve acil durum içindir ([ADR 0079](adr/0079-the-keycloak-console-is-for-settings-and-emergencies-and-its-changes-reach-cores-audit.md)).
- Uygulamalar Authorization Code akışı, PKCE/PAR ve kendi istemci rollerini
  kullanır. Her API sürecinin kendi resource server istemcisi vardır
  ([ADR 0019](adr/0019-one-resource-server-per-api.md)).
- Grup üyeliği kulüp üyeliği ve ekip yapısının kaynağıdır. Aynı gerçeği ikinci
  bir realm rolü veya uygulama tablosuyla çoğaltmayız.
- `account-center`, Keycloak'ın yerine geçmez; kullanıcıya markalı self-servis
  deneyimi sunan BFF sınırıdır ([ADR 0043](adr/0043-account-center-owns-every-self-service-action-keycloak-extended-by-spi.md)).
- Yönetim paneli token'ları kendi sunucusunda tutar ve yalnız çağırdığı API'ye
  açılan token kullanır ([ADR 0058](adr/0058-admin-panel-keeps-tokens-on-its-server.md)).

## Servisler arası iletişim

- **Komut (HTTP).** Sonucu beklenen istek: posta ve bildirim gönderimi, hesap
  silme komutu, haber yayını. Çağıran servis hesabıyla (client credentials)
  gelir; uç `/v1` altındadır ve uygulama izniyle korunur ([ADR 0101](adr/0101-service-to-service-endpoints-are-public-v1-routes-guarded-by-application-permissions.md)).
- **Olay (RabbitMQ).** Olup biten bir şeyin haberi. Her yayıncının kendi topic
  exchange'i vardır (`keycloak.events`, `forms.events`, `core.events`).
  Yayıncı olayı iş kaydıyla aynı işlemde giden kutusuna yazar; tüketici
  tekrarları olay kimliğiyle eler. Mesaj kimlik taşır, kişisel veri taşımaz
  ([ADR 0071](adr/0071-cross-service-events-go-through-rabbitmq-and-core-orchestrates.md)). Olaylar ve sözleşmeleri: [olay kataloğu](events/README.md).
- **Ortak platform hizmetleri.** Kullanıcı okuma, medya, kısa link ve hesap
  erişim kapısı Core'un herkese açtığı hizmetlerdir; teslim hizmeti
  SkyNotify'dır ([ADR 0071](adr/0071-cross-service-events-go-through-rabbitmq-and-core-orchestrates.md), [ADR 0070](adr/0070-communication-is-one-service-core-says-what-and-to-whom-the-service-picks-the-channel.md)).

## Dağıtım modeli

- Her çalışan depo kendi imajını ve GitHub Actions iş akışını üretir; imajlar
  GHCR'dedir. Dokploy imajı çeker, sunucuda derleme yapılmaz ([ADR 0028](adr/0028-dokploy-pulls-ghcr-platform-postgres.md)).
- main kendiliğinden sandbox'a gider. production'a main'in ağacı squash'lı tek
  commit olarak geçer ve main'de test edilmiş imaj terfi eder; yeniden
  derlenmez. Geri dönüş önceki imajladır ([ADR 0089](adr/0089-main-goes-to-sandbox-production-promotes-the-same-tree-from-a-squashed-branch.md)).
- Üretim dağıtımları değişmez imaj digest'iyle doğrulanır; `latest`, `sandbox`
  ve `production` yalnızca işaretçi etiketlerdir.
- İki ortam vardır: sandbox ve production. Veritabanları, RabbitMQ ve sırlar
  ortam başına ayrıdır. Veri servisleri yalnız onları kullanan uygulamalarla
  paylaştıkları özel ağlardadır ([ADR 0061](adr/0061-data-services-live-on-private-networks.md)).
- Ortam onayları yalnızca gerçek bir operasyonel ayrım gerektiğinde kullanılır.
  Keycloak sürümlerinde her koşuda manuel onay yoktur; fiziksel WebAuthn kanıtı
  commit'e bağlı otomatik bir yayın kapısıdır.
- Ortam değişkenleri ve sırlar bu hub'da tutulmaz. Hub'daki tek çalıştırılabilir
  yapılandırma yerel demo kurulumudur: [deploy/quickstart](../deploy/quickstart/README.md).

## Emekliye ayrılan parçalar

- Eureka servis keşfi
- Spring Cloud Gateway katmanı
- LDAP tabanlı üye kaynağı
- OPA ile dış yetki kararı ([ADR 0005](adr/0005-in-process-authz-not-opa.md))
- `super-skylab` Java monoliti
- `cms-backend` (yerine inscribed, [ADR 0056](adr/0056-cms-is-stock-inscribed-cms-backend-is-retired.md))
- Hub içindeki ortak OPA, RabbitMQ ve gözlemlenebilirlik Compose yığınları.
  RabbitMQ sonra ortam başına ayrı bir servis olarak geri geldi ([ADR 0071](adr/0071-cross-service-events-go-through-rabbitmq-and-core-orchestrates.md));
  eski yığın kullanılmaz.

Bu parçaların geçmişi `legacy/e-skylab-monolith-2026-09-20` etiketindedir;
aktif mimarinin parçası olarak dağıtılmazlar. GHCR'de kalan imajları:
[kullanılmayan imajlar](repositories.md#kullanılmayan-imajlar).
