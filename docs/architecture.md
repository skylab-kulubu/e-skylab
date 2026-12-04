# Platform architecture

Platformun sınırları ve ilkeleri. Ürünlerin listesi ve sahipleri
[depo kataloğunda](repositories.md), kararların gerekçesi
[ADR'lerde](adr/README.md), kavramlar [ortak alan dilinde](../CONTEXT.md).

## İlkeler

1. **Her ürün kendi deposunda yaşar.** Derleme, test, sürüm ve dağıtım o depoda
   tanımlanır.
2. **Keycloak kimliğin kaynağıdır.** Uygulamalar ayrı kullanıcı dizinleri veya
   LDAP tabanlı ikinci bir üyelik modeli kurmaz (ADR 0003, ADR 0008).
3. **Core kulüp alanının kaynağı ve orkestratördür.** Etkinlik, bilet, katılım,
   sertifika, SkyPass, ekip ve kulüp profilinin uygulama verileri Core'da
   tutulur. Servisler arası koordinasyonu Core yürütür; alan servisleri Core'u
   bilmez (ADR 0071).
4. **Yetki Microsoft modelindedir.** Uygulama geneli izinler client rolü, ekip
   izinleri grup yoludur; roller yalnız gruplar üzerinden verilir (ADR 0059,
   ADR 0076).
5. **Servisler açık sınırlarla konuşur.** Eureka veya merkezi Spring Gateway
   yoktur. Dış yönlendirme ters vekil üzerinden yürür. Sonucu beklenen istekler
   belgelenmiş `/v1` HTTP uçlarıdır; servisler arası uç servis hesabının client
   rolüyle korunur (ADR 0101). Olup biten bir şeyin haberi RabbitMQ olayıdır
   (ADR 0071).
6. **Veri sahipliği paylaşılmaz.** Her servis kendi şemasını ve geçişlerini
   yönetir; başka bir servisin tablolarına doğrudan yazmaz.
7. **Silme geri alınabilir olmalıdır.** Ürün verilerinde varsayılan yaklaşım
   arşivleme ve denetlenebilir yaşam döngüsüdür (ADR 0042). Güvenlik, saklama
   süresi veya gizlilik nedeniyle fiziksel silme gerekiyorsa ürün deposunda
   açıkça belgelenir.
8. **Sırlar kodda ve ortam ayarında durmaz.** Değerler OpenBao'dadır; ortam
   ayarında referans durur (ADR 0049).

## Sınırlar

| Alan | Kaynak | Tüketiciler |
| --- | --- | --- |
| Kimlik, oturum, grup ve istemci rolleri | `e-skylab-keycloak` | Tüm giriş yapan uygulamalar |
| Etkinlik, kullanıcı gölgesi, ekip, bilet, katılım, sertifika, SkyPass, medya, kısa link | `core-backend` | Yönetim paneli, mobil, siteler, hesap merkezi ve bağlı servisler |
| Genel site içeriği; haber ve duyurunun yayımlanmış hâli | inscribed (ADR 0056, ADR 0099) | `skylab-site`, öbür siteler; yayına yalnız Core yazar |
| Formlar ve yanıtlar | `forms-backend` | `forms-frontend`; Core olayları tüketir |
| Bildirim ve posta: şablon, liste, onay ve gönderim (SkyNotify) | `skynotify-backend` | `skynotify-frontend`, gönderim komutu veren servisler |
| Kulüp adresleri ve ortak `info@` kutusu (SkyMail, ADR 0100) | `skymail-backend` | `skymail-frontend` |
| Kullanıcı self-servis işlemleri | `account-center` BFF | Tarayıcı; arkada Keycloak ve Core sözleşmeleri |

## Kimlik akışı

- `e.yildizskylab.com` üzerinde Keycloak çalışır.
- Login teması, SPI'lar (`spi/`), realm uzlaştırma betikleri ve Keycloak imajı
  yalnızca `e-skylab-keycloak` deposundadır. Realm ayarı koddan uzlaştırılır; konsol
  ayar ve acil durum içindir (ADR 0079).
- Uygulamalar Authorization Code akışı, PKCE/PAR ve kendi istemci rollerini
  kullanır. Her API sürecinin kendi resource server istemcisi vardır
  (ADR 0019).
- Grup üyeliği kulüp üyeliği ve ekip yapısının kaynağıdır. Aynı gerçeği ikinci
  bir realm rolü veya uygulama tablosuyla çoğaltmayız.
- `account-center`, Keycloak'ın yerine geçmez; kullanıcıya markalı self-servis
  deneyimi sunan BFF sınırıdır (ADR 0043).
- Yönetim paneli token'ları kendi sunucusunda tutar ve yalnız çağırdığı API'ye
  açılan token kullanır (ADR 0058).

## Servisler arası iletişim

- **Komut (HTTP).** Sonucu beklenen istek: posta ve bildirim gönderimi, hesap
  silme komutu, haber yayını. Çağıran servis hesabıyla (client credentials)
  gelir; uç `/v1` altındadır ve uygulama izniyle korunur (ADR 0101).
- **Olay (RabbitMQ).** Olup biten bir şeyin haberi. Her yayıncının kendi topic
  exchange'i vardır (`keycloak.events`, `forms.events`, `core.events`).
  Yayıncı olayı iş kaydıyla aynı işlemde giden kutusuna yazar; tüketici
  tekrarları olay kimliğiyle eler. Mesaj kimlik taşır, kişisel veri taşımaz
  (ADR 0071). Olaylar ve sözleşmeleri: [olay kataloğu](events/README.md).
- **Ortak platform hizmetleri.** Kullanıcı okuma, medya, kısa link ve hesap
  erişim kapısı Core'un herkese açtığı hizmetlerdir; teslim hizmeti
  SkyNotify'dır (ADR 0071, ADR 0070).

## Dağıtım modeli

- Her çalışan depo kendi imajını ve GitHub Actions iş akışını üretir; imajlar
  GHCR'dedir. Dokploy imajı çeker, sunucuda derleme yapılmaz (ADR 0028).
- main kendiliğinden sandbox'a gider. production'a main'in ağacı squash'lı tek
  commit olarak geçer ve main'de test edilmiş imaj terfi eder; yeniden
  derlenmez. Geri dönüş önceki imajladır (ADR 0089).
- Üretim dağıtımları değişmez imaj digest'iyle doğrulanır; `latest`, `sandbox`
  ve `production` yalnızca işaretçi etiketlerdir.
- İki ortam vardır: sandbox ve production. Veritabanları, RabbitMQ ve sırlar
  ortam başına ayrıdır. Veri servisleri yalnız onları kullanan uygulamalarla
  paylaştıkları özel ağlardadır (ADR 0061).
- Ortam onayları yalnızca gerçek bir operasyonel ayrım gerektiğinde kullanılır.
  Keycloak sürümlerinde her koşuda manuel onay yoktur; fiziksel WebAuthn kanıtı
  commit'e bağlı otomatik bir yayın kapısıdır.
- Ortam değişkenleri ve sırlar bu hub'da tutulmaz. Hub'daki tek çalıştırılabilir
  yapılandırma yerel demo kurulumudur: [deploy/quickstart](../deploy/quickstart/README.md).

## Emekliye ayrılan parçalar

- Eureka servis keşfi
- Spring Cloud Gateway katmanı
- LDAP tabanlı üye kaynağı
- OPA ile dış yetki kararı (ADR 0005)
- `super-skylab` Java monoliti
- `cms-backend` (yerine inscribed, ADR 0056)
- Hub içindeki ortak OPA, RabbitMQ ve gözlemlenebilirlik Compose yığınları.
  RabbitMQ sonra ortam başına ayrı bir servis olarak geri geldi (ADR 0071);
  eski yığın kullanılmaz.

Bu parçaların geçmişi `legacy/e-skylab-monolith-2026-09-20` etiketindedir;
aktif mimarinin parçası olarak dağıtılmazlar. GHCR'de kalan imajları:
[kullanılmayan imajlar](repositories.md#kullanılmayan-imajlar).
