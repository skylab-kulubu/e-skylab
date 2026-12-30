# Hızlı kurulum: SKY LAB platformu yerelde

> **YALNIZ YEREL DEMO — production'da kullanma.** Parolalar rastgele ama `.env` dosyasında düz
> durur, sertifikalar bu bilgisayara özel bir CA'dan gelir, bütün postalar sahte bir kutuya düşer.

Bu klasör platformu GitHub Container Registry'deki (GHCR) hazır imajlardan tek komutla ayağa kaldırır:
Keycloak (giriş), core, hesap merkezi, SkyNotify, SkyMail, CMS ve bunların altyapısı (Postgres,
Redis, RabbitMQ, sahte SMTP). Kaynak kodu derlenmez; yalnız yönetim paneli istenirse kaynaktan
derlenir (aşağıda, [panel profili](#istege-bagli-profiller)).

## Kısaca

```bash
git clone https://github.com/skylab-kulubu/e-skylab.git
cd e-skylab
bash scripts/quickstart-secrets.sh
cd deploy/quickstart
docker compose up -d
```

Sonra tarayıcıda <https://my.localhost> (hesap merkezi). Kullanıcı adları ve parolalar
[demo kullanıcılar](#demo-kullanıcılar) bölümünde. İlk açılış imajların inmesi ve Keycloak'ın
realm'i kurmasıyla birkaç dakika sürer.

## Gereksinimler

| Gerekli | Not |
| --- | --- |
| Docker Engine ya da Docker Desktop, Compose v2 | `docker compose version` çalışmalı. Docker'a en az 6 GB bellek ver. |
| `bash`, `openssl`, `sed` | macOS'taki hazır `/bin/bash` 3.2 ve LibreSSL yeterli. Windows'ta WSL2 içinden çalıştır. |
| Boş 443 portu (yalnız `127.0.0.1`) | Doluysa [sorun giderme](#sorun-giderme). |
| Yaklaşık 6 GB disk | İmajlar ve veritabanları. |
| Apple Silicon'da amd64 emülasyonu | SKY LAB imajları bugün yalnız `linux/amd64` yayımlanır ([ADR 0103](../../docs/adr/0103-products-are-versioned-with-semver-and-a-release-tags-the-image-built-once-on-main.md) ile arm64 de gelecek). Docker Desktop → Settings → General → "Use Rosetta for x86_64/amd64 emulation" açık olsun; açılış yine de yavaştır. |

## Adım adım

1. **Sırları üret.** Depo kökünde:

   ```bash
   bash scripts/quickstart-secrets.sh
   ```

   Betik `deploy/quickstart/.env` dosyasını `.env.example`'dan üretir (her `__URET...__` değeri
   `openssl rand` ile rastgele, dosya `chmod 600`), bu bilgisayara özel bir CA ve sunucu sertifikası
   yazar, RabbitMQ tanım dosyasını demo kullanıcısının parola özetiyle doldurur. Hepsi
   `deploy/quickstart/generated/` altındadır ve git dışıdır. Var olan `.env`'e `--force` olmadan
   dokunmaz.

2. **Tarayıcıya yerel CA'yı tanıt** (önerilir; atlarsan her adreste bir kez sertifika uyarısını
   geçmen gerekir). CA yalnız `localhost` ve alt adları ile `mailpit` için sertifika imzalayabilir
   (X.509 ad kısıtı) ve özel anahtarı üretimden hemen sonra silinir; bu CA ile başka sertifika
   üretilemez.

   | Sistem | Komut (depo kökünde) |
   | --- | --- |
   | macOS (Safari, Chrome, Edge) | `security add-trusted-cert -r trustRoot -k ~/Library/Keychains/login.keychain-db deploy/quickstart/generated/ca/ca.crt` (parola sorar) |
   | Debian/Ubuntu sistemi | `sudo cp deploy/quickstart/generated/ca/ca.crt /usr/local/share/ca-certificates/skylab-quickstart.crt && sudo update-ca-certificates` |
   | Linux'ta Chrome/Chromium | `certutil -d sql:$HOME/.pki/nssdb -A -t C,, -n skylab-quickstart -i deploy/quickstart/generated/ca/ca.crt` (`libnss3-tools`) |
   | Firefox (her sistem) | Ayarlar → Gizlilik ve Güvenlik → Sertifikaları göster → Yetkililer → İçe aktar → `ca.crt`, "web sitelerini tanımla" işaretli |
   | Windows (WSL2 + Windows tarayıcısı) | `ca.crt`'yi Windows'a kopyala, PowerShell'de `certutil -user -addstore Root ca.crt` |

   Kaldırmak için macOS'ta `security delete-certificate -c "SKY LAB quickstart yerel CA" ~/Library/Keychains/login.keychain-db`;
   Debian/Ubuntu'da dosyayı sil ve `sudo update-ca-certificates --fresh`.

3. **Başlat.**

   ```bash
   cd deploy/quickstart
   docker compose up -d
   docker compose ps
   ```

   `keycloak`, `core`, `account-center`, `skynotify-backend`, `skymail-backend` ve `inscribed`
   "healthy" olunca hazırdır. `account-center-migrate` şemayı kurup "exited (0)" durumunda kalır; bu
   beklenir.

4. **Sına** (isteğe bağlı; `curl` ve `jq` gerekir). Depo kökünde:

   ```bash
   bash deploy/quickstart/sinama/uctan-uca.sh
   ```

   Sağlık uçlarını, yerel CA ile HTTPS'i, realm'i, hesap merkezi girişinin Keycloak'a gidişini ve
   SkyNotify'ın Mailpit'e posta gönderişini sınar. Aynı betik GitHub Actions'ta haftada bir ve bu
   klasör değişince koşar (`.github/workflows/quickstart.yml`), orada tarayıcıyla giriş de yapılır.

## Adresler

Hepsi `https://` ve yalnız bu bilgisayardan erişilir. Konteynerler de aynı adresleri kullanır (ters
vekil `caddy` bu adları konteyner ağında taşır), bu yüzden token'ların `iss` değeri tarayıcıda ve
servislerde aynıdır.

| Adres | Ne | Production karşılığı |
| --- | --- | --- |
| <https://my.localhost> | Hesap merkezi | `my.yildizskylab.com` |
| <https://e.localhost> | Keycloak (giriş sayfası, realm `e-skylab`); yönetim konsolu `/admin` | `e.yildizskylab.com` |
| <https://notify.localhost> | SkyNotify arayüzü | `notify.yildizskylab.com` |
| <https://mail.localhost> | SkyMail arayüzü (sahte info@ kutusu) | `mail.yildizskylab.com` |
| <https://api.localhost> | core API (`/v1/...`), SkyNotify API (`/api/skynotify/...`), CMS API (`/api/cms/...`) | `api.yildizskylab.com` |
| <https://admin.localhost> | Yönetim paneli; yalnız `panel` profiliyle | `admin.yildizskylab.com` |
| <https://mailpit.localhost> | Sahte posta kutusu: Keycloak ve SkyNotify'ın gönderdiği her posta | — |
| <https://rabbitmq.localhost> | RabbitMQ yönetim arayüzü (kullanıcı `QS_RABBITMQ_USERNAME`) | — |

## Demo kullanıcılar

Parolalar `.env` dosyasındadır, ekrana basılmaz:

```bash
grep -E 'QS_(DEMO|KEYCLOAK_ADMIN|RABBITMQ)_' deploy/quickstart/.env
```

| Kullanıcı | Gruplar | Ne yapabilir |
| --- | --- | --- |
| `demo-yonetici` (`QS_DEMO_ADMIN_PASSWORD`) | `/ADMIN`, `/UYELER`, `/UYELER/YK` | Privileged ([ADR 0059](../../docs/adr/0059-authorization-follows-the-microsoft-model.md)): core'da yönetici, SkyNotify'da gönderim ve onay, SkyMail'de kulüp kutusu (`skymail:use`, `skymail:manage`), panelde (profil açıksa) her şey |
| `demo-uye` (`QS_DEMO_MEMBER_PASSWORD`) | `/UYELER` | Sıradan üye: hesap merkezi; SkyNotify ve SkyMail rol istediği için onlara giremez |
| `QS_KEYCLOAK_ADMIN_USERNAME` (`QS_KEYCLOAK_ADMIN_PASSWORD`) | master realm | Keycloak yönetim konsolu (<https://e.localhost/admin>) |

Demo e-posta adresleri `demo.yildizskylab.com` altındadır (`demo-uye@demo.yildizskylab.com`). SkyNotify
`.test` ve `example.com` gibi ayrılmış adlara posta göndermez; Mailpit her postayı tutar, hiçbiri dışarı
çıkmaz.

Realm'deki grup ağacı production'ın iskeletidir: `/ADMIN` ve `/UYELER/YK`, `/UYELER/DK` Privileged
kökler, `/ROLLER` altında SkyNotify rol grupları (e-skylab-keycloak `config/role-groups.json`). Yeni
kullanıcıyı Keycloak konsolundan ekleyip bu gruplara koyabilirsin.

## Yerelde neyin çalıştığı

| Servis | İmaj (varsayılan etiket) | Durum |
| --- | --- | --- |
| Keycloak | `ghcr.io/skylab-kulubu/e-skylab-keycloak:production` | Parolayla giriş, şifre sıfırlama postası (Mailpit), olaylar RabbitMQ'ya. Giriş sayfası SKY LAB temasıyla açılır: "E-postayla devam et", sonra kullanıcı adı ve parola. SKY LAB'in e-posta koduyla giriş ve kayıt akışları kurulmaz. |
| core | `ghcr.io/skylab-kulubu/core-backend:production` | API, veritabanı göçleri, Keycloak olaylarını tüketme. SkyPass anahtarı açılışta rastgele üretilir. |
| Hesap merkezi | `ghcr.io/skylab-kulubu/account-center:production` | Giriş, özet, oturumlar, parola, kulüp profili (core), Bildirimlerim (SkyNotify). Kısmen: okul/kişisel e-posta alanları realm'de tanımlı değil. |
| SkyNotify | `ghcr.io/skylab-kulubu/skynotify-backend` ve `skynotify-frontend` `:production` | Arayüz, listeler, gönderim; postalar Mailpit'e. Şablonlar boş başlar (production'daki tohum şablonları yok). |
| SkyMail | `ghcr.io/skylab-kulubu/skymail-backend` ve `skymail-frontend` `:latest` | Bellek içi sahte Microsoft Graph ile (`SKYMAIL_GRAPH=fake`): kutu ve gönderim yereldir, yeniden başlatınca kutu sıfırlanır. |
| CMS (inscribed) | `ghcr.io/fatiihnaz/inscribed:2` | API ayakta ve Keycloak token'larını doğrular; site istemcisi tanımlı olmadığından içerik yoktur. |
| Altyapı | `postgres:17-alpine`, `redis:7-alpine`, `rabbitmq:4.2-management-alpine`, `ghcr.io/axllent/mailpit:v1.28`, `caddy:2-alpine` | Tek Postgres içinde uygulama başına veritabanı ([ADR 0002](../../docs/adr/0002-single-postgres-instance.md)); RabbitMQ topolojisi production'ınkiyle aynı ([ADR 0071](../../docs/adr/0071-cross-service-events-go-through-rabbitmq-and-core-orchestrates.md)). |

Yerelde **çalışmayanlar** (production'a özgü dış bağımlılıklar kapalı ya da boş):

| Ne | Neden |
| --- | --- |
| YTÜ Microsoft ile giriş ve hesap bağlama | Realm'de kimlik sağlayıcısı yok. |
| Gerçek posta gönderimi (Microsoft Graph, Exchange) | Bütün postalar Mailpit'e düşer; SkyMail sahte Graph kullanır. |
| Medya yükleme, profil fotoğrafı, CDN (Cloudflare R2) | R2 ayarları boş; yükleme uçları kapalı ya da hata verir. |
| Google Wallet'ta SkyPass | Kapalı (`SKYPASS_GOOGLE_WALLET_ENABLED` ayarlanmaz). |
| Turnstile (bot doğrulaması) | Yerelde yok. |
| Passkey (geçiş anahtarı) | Denenmedi; relying party ayarı production alan adına göredir. |
| Hesap silme ve erişim engeli (Redis kapısı) | `ACCOUNT_ERASURE_MODE=off`, `ACCOUNT_ACCESS_GATE_MODE=off`. |
| core'un hoş geldin ve bildirim postaları | SkyNotify'da şablon tohumu olmadığından gönderilmez. |
| Forms | Ayrı bir üründür ve bu kuruluma girmez; kendi depolarındaki (`skylab-kulubu/forms-backend`, `skylab-kulubu/forms-frontend`) kurulum belgelerine bak. |
| Yönetim paneli (varsayılan) | Yayımlanan panel imajı API adresini derleme anında gömer (`api.yildizskylab.com`); yerelde ancak `panel` profiliyle kaynaktan derlenir. |

<a id="istege-bagli-profiller"></a>

## İsteğe bağlı profiller

```bash
# Yönetim paneli: core-frontend kaynaktan, yerel adreslerle derlenir (ilk sefer uzun sürer).
docker compose --profile panel up -d --build

# Sertifika ve bilet PDF'leri: Gotenberg ve core-pdf-tools.
# Önce .env'de QS_PDF_TOOLS_URL=http://pdf-tools:8080 yaz.
docker compose --profile belge up -d
```

Panel profili `QS_PANEL_GIT_REF` (varsayılan `main`) ref'ini GitHub'dan çeker ve derler; bu yerel
bir derlemedir, GHCR imajı değildir. Giriş `demo-yonetici` ile.

İmaj etiketleri `.env`'deki `QS_TAG_*` değişkenleriyle değişir (ör. `QS_TAG_CORE=sandbox`).
Değiştirdikten sonra `docker compose up -d`.

## Nasıl çalışır

- **Tek ters vekil.** `caddy` 443'te dinler, sertifikayı yerel CA'dan alır ve her `*.localhost`
  adını bir servise yönlendirir. Bu adlar konteyner ağında `caddy`'nin takma adlarıdır; bir
  konteyner `https://e.localhost`'u çağırdığında da `caddy`'ye gider. Konteynerler yerel CA'ya
  `NODE_EXTRA_CA_CERTS` (Node) ve `SSL_CERT_DIR` (Go) ile güvenir.
- **Neden HTTPS.** Hesap merkezi `APP_URL`, `OIDC_ISSUER`, `CORE_API_URL` için yalnız HTTPS kabul
  eder; oturum çerezleri `Secure` ve `__Host-` önekli; SkyNotify SMTP'de STARTTLS ister.
- **iss dış adres, sunucudan sunucuya iç adres.** Token'ların `iss` değeri her zaman
  `https://e.localhost/realms/e-skylab`'dır. Ayrı ayarı olan yerlerde iç adres kullanılır: core'un
  anahtar (JWKS) ve Admin REST çağrıları, SkyNotify'ın Admin REST çağrıları ve inscribed'ın keşif
  belgesi `http://keycloak:8080`'den gelir (`KC_HOSTNAME_BACKCHANNEL_DYNAMIC=true` keşif belgesindeki
  arka kanal adreslerini isteğin adresine göre yazar). Tek adres alan ayarlar (hesap merkezi,
  SkyNotify/SkyMail token doğrulaması, arayüzlerin girişi) dış adresi `caddy` üzerinden çağırır.
- **Realm.** `keycloak/e-skylab-realm.json` ilk açılışta içe aktarılır; `${QS_...}` yer tutucularını
  Keycloak konteynerin ortamından doldurur. İstemciler production istemci kimlikleriyle aynıdır
  (`account-center`, `admin`, `skynotify`, `skymail`, `core`, `skynotify-backend`,
  `skymail-service`, `skycms`); hesap merkezinin mapper'ları e-skylab-keycloak `config/`
  dosyalarından birebir alınmıştır. Realm production'daki uzlaştırıcıyla
  (`reconcile-account-center.sh`) kurulmaz; o betik production adlarına ve öncül istemcilere göre
  yazılmıştır.
- **RabbitMQ.** `rabbitmq/definitions.template.json` production topolojisidir (vhost `skylab`,
  exchange, kuyruk, bağ, policy) ve tek demo kullanıcısı. Tanım dosyasıyla açılan düğüm varsayılan
  `guest` kullanıcısını oluşturmaz.

## Sıfırlama

```bash
docker compose down -v          # konteynerler ve bütün veriler (Postgres, RabbitMQ) silinir
docker compose up -d            # aynı .env ile temiz başlangıç
```

Sırları ve sertifikayı da yenilemek için önce `docker compose down -v`, sonra depo kökünde
`bash scripts/quickstart-secrets.sh --force`. Yeni CA'yı tarayıcıya yeniden tanıtman gerekir; eskisini
kaldır. Sunucu sertifikası 397 gün geçerlidir; süresi dolunca aynı yol.

Realm dosyasında değişiklik yaptıysan Keycloak onu yalnız boş veritabanında içe aktarır:
`docker compose down -v` gerekir.

## Sorun giderme

| Belirti | Çözüm |
| --- | --- |
| `required variable QS_... is missing a value: .env yok` | Depo kökünde `bash scripts/quickstart-secrets.sh`, sonra yine `deploy/quickstart` içinde `docker compose up -d`. |
| `bind: address already in use` (443) | 443'ü kullanan programı kapat ya da `.env`'de `QS_HTTPS_PORT=8443` yap ve her `QS_*_ORIGIN` değerine `:8443` ekle (ör. `https://e.localhost:8443`); sonra `docker compose down -v && docker compose up -d`. Linux'ta rootless Docker 1024 altındaki portu açamaz; aynı yol. |
| Tarayıcı "bağlantı gizli değil" diyor | Yerel CA tanıtılmamış (adım 2). Tanıttıysan tarayıcıyı tamamen kapatıp aç. |
| SkyNotify arayüzü veri getirmiyor ama giriş açık | Tarayıcı `https://api.localhost`'a güvenmiyor: CA'yı tanıt ya da <https://api.localhost/v1/health> adresini bir kez açıp uyarıyı geç. |
| `keycloak` uzun süre "starting" | Apple Silicon'da emülasyon yavaştır; `docker compose logs -f keycloak`. Rosetta ayarını aç. |
| Hesap merkezi "sözleşme" hatası gösteriyor | Realm eski bir dosyadan kurulmuş olabilir: `docker compose down -v && docker compose up -d`. |
| `*.localhost` adresi açılmıyor | Chrome, Firefox, Edge ve macOS bu adları kendileri `127.0.0.1`'e çözer. Çözmeyen bir sistemde `/etc/hosts`'a `127.0.0.1 e.localhost my.localhost api.localhost notify.localhost mail.localhost admin.localhost mailpit.localhost rabbitmq.localhost` ekle. |
| Bir servisin neden düştüğünü görmek | `docker compose ps -a` ve `docker compose logs --tail 200 <servis>`. |
