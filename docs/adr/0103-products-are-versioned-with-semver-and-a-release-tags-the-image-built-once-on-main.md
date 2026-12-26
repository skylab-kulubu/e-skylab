---
status: accepted
---

# Ürünler SemVer sürümüyle yayımlanır; her yayın bir `vX.Y.Z` etiketi, bir GitHub Release ve değişiklik notu alır; sürüm etiketi main'de bir kez derlenmiş imaja eklenir, yeniden derlenmez; imajlar GHCR'de kalır

_Güncelleme (2026-12-04): imaj taraması kararda yoktu; aşağıdaki ekte karara bağlandı (ortak iş akışlarında, yalnız raporlar). İkinci ek: uygulamanın ilk adımları, ilk sürümlerdeki üç sapma (gerekçe, kapanış, sahip) ve karar 12'ye ek olarak ortak iş akışlarının `vX.Y.Z` sürümü; ilk etiket `v2.0.0` verildi._

_Güncelleme (2026-12-07): sapma 4 (imza yok) kapandı. Ürün imajları GitHub artifact attestation alır ve production terfisinde doğrulanır; tutmazsa terfi durur (ADR-0105 karar 6). Ürünler geçene dek geçiş sapması sürer (ADR-0105 sapma 10); ortak akışı kullanmayan imajlar ekteki sapma 2'dedir. Ayrıntı en alttaki ekte._

ADR-0089 yayının nasıl yapıldığını yazdı: main kendiliğinden sandbox'a gider, production'a aynı ağacın imajı squash'lı production dalıyla terfi eder. Yayının bir adı yoktur. Bugün production'da ne koştuğu `:production` etiketinin o anki digest'iyle, geçmişte ne koştuğu da yayın sihirbazlarının makbuzlarıyla bilinir. Kulüp dışından biri platformu kurmak istediğinde seçebileceği kararlı bir sürüm yoktur; `:latest` main'i, yani sandbox'ı gösterir.

Depolar arasında da tek bir düzen yok (2026-12-04 taraması):
- Yalnız skynotify-backend'in SemVer git etiketleri var (`v1.0.0`–`v1.2.5`, sonuncusu 2026-05-31). skynotify-frontend'de `1.0.0` (v'siz) ve `v1.1.0` var. Öbür ürünlerde sürüm etiketi yok; e-skylab-keycloak'taki tek etiket (`v26.7.4`) Keycloak'ın sürümüdür, ürünün değil.
- İmaj etiketleri üç şemada: `sha-<7>` (SkyMail, SkyNotify), tam SHA ve `tree-<ağaç>` (core-backend), `candidate-<sha>` ve `production-<sha7>` (account-center, core-frontend).
- Sürüm etiketini dinleyen iki iş akışı da (core-backend `ghcr.yml`, SkyNotify ve SkyMail `release.yml`) etiket gelince imajı **yeniden derliyor**. Yani bir etiket bugün main'de test edilmiş baytı değil, aynı kaynaktan yeni bir derlemeyi adlandırırdı.
- Değişiklik notu yok. GitHub Release'leri elle ve "Full Changelog" bağlantısıyla açılmış.
- SBOM, imza ve imaj taraması hiçbir iş akışında yok.

Karar (Yusuf, 2026-12-04: "sektör standardıyla tam"; ayrıntılar platform ekibinin paket taramasından: `release-please` hayır, cosign şimdilik hayır, SBOM evet, npm npmjs'te, ortak CI iş akışları e-skylab'da):

## Karar

1. **Her ürün SemVer 2.0 sürümü taşır.** Yayın `vX.Y.Z` git etiketi ve aynı adlı GitHub Release'tir. Bir servisin "public API"si dışarıya verdiği her sözleşmedir: `/v1` HTTP uçları, yayımladığı olaylar (AsyncAPI), ortam ayarları ve veritabanı göçlerinin geri dönülebilirliği.
   - **MAJOR:** bu sözleşmelerden birini kıran değişiklik. Bir alanın ya da ucun kalkması, olay şemasının kırılması, varsayılanı olmayan yeni zorunlu ayar ya da önceki sürümün üstünde çalışamayacağı bir göç. HTTP'de bu pratikte yeni bir yol sürümüdür (`/v2`); nadirdir.
   - **MINOR:** geriye uyumlu yeni özellik (yeni uç, yeni alan, genişleten göç, varsayılanı kapalı yeni bayrak).
   - **PATCH:** yalnız düzeltme.
   - production'da kullanılan her ürün en az `v1.0.0`'dır: SemVer 2.0 §5'e göre 1.0.0 public API'yi tanımlar ve production'da kullanılan yazılım zaten 1.0.0 olmalıdır (SemVer SSS). Sürüm etiketi olmayan ürünler `v1.0.0`'dan başlar: core-backend, account-center, e-skylab-keycloak, skymail-backend, skymail-frontend. Sürüm serisi olan ürünler kendi serisinden devam eder, çünkü yayımlanmış etiket yeniden kullanılamaz: skynotify-backend `v1.3.0`'dan (son `v1.2.5`), skynotify-frontend `v1.2.0`'dan (son `v1.1.0`). `v0.x.y` yalnız henüz production'da kullanılmayan ürün ve paket içindir. Ürün sürümü taban yazılımın sürümünden bağımsızdır: e-skylab-keycloak'ın sürümü Keycloak'ın sürümü değildir; Keycloak sürümü değişiklik notunda ve imajın etiketlerinde (OCI label) yazar.
2. **Sürüm etiketi main'deki yayınlanan commit'e konur.** production dalındaki squash commit P'nin ağacı main'deki M'nin ağacına eşittir ve imaj M'de derlenmiştir (ADR-0089). `vX.Y.Z` M'yi gösterir; Release gövdesinin ilk satırı "production P (ağaç T) = main M" der. Hotfix'te (main'de olmayan ağaç) etiket production'daki hotfix commit'ine konur ve sürüm PATCH'tir.
3. **Etiketi ve Release'i yayın sihirbazı açar.** Sihirbazın tam SHA kapısı geçip production'da çalışan konteynerin digest'i GHCR'dekiyle eşleşince sihirbaz sürümü hesaplar, değişiklik notunu üretir ve `gh release create vX.Y.Z --target M --notes-file …` koşar. Soru sormaz; plan dışı bir şeyde (hesaplanan sürüm zaten var, aralıkta kırıcı değişiklik ama MAJOR beklenmiyor) durur (ADR-0089 karar 6). `release-please` ve benzeri "sürüm PR'ı" açan araçlar kullanılmaz.
4. **Sürüm etiketi imajı yeniden derlemez.** Etiket iş akışı yalnız var olan imaja ek etiket koyar (`docker buildx imagetools create`, `crane tag` ya da `regctl` karşılığı) ve kaynak ile yeni etiketlerin digest'inin aynı olduğunu doğrular. Kaynak imaj yoksa iş akışı başarısız olur; hiçbir koşulda derlemeye düşmez. core-backend `ghcr.yml`'nin ve SkyNotify/SkyMail `release.yml`'nin bugünkü etiket dalları bu kurala göre düzeltilir.
5. **İmaj etiketleri ve anlamları.**

   | Etiket | Ne gösterir | Değişir mi |
   | --- | --- | --- |
   | `vX.Y.Z` | O yayının imajı; git etiketinin adıyla aynı | Hayır |
   | `sha-<7>` | O commit'te derlenen imaj; bütün depolarda ortak kısa ad | Hayır |
   | `vX.Y`, `vX` (X ≥ 1) | O dizideki son yayın | Evet, yeni yayınla ilerler |
   | `latest` | Son kararlı yayın | Evet, yeni yayınla ilerler |
   | `sandbox`, `production` | Platformun kendi ortamında o an koşan imaj | Evet; dış kurulumda kullanılmaz |

   - Değişmez etiketler bir kez yazılır, yeniden yazılmaz. Yanlış bir yayın silinmez; üstüne yeni PATCH çıkar.
   - main push'u artık `latest` basmaz; `latest` yalnız yayınla ilerler.
   - Depoların bugünkü ek etiketleri (`tree-<ağaç>`, `candidate-<sha>`, tam SHA) sihirbazların tam SHA kapısı onlara dayandığı için kalır; `sha-<7>` yanlarına eklenir.
6. **production digest'le tanımlanır.** production'da çalışan imaj bir digest'tir: yayın sihirbazı çalışan konteynerin digest'ini sürüm etiketininkiyle karşılaştırır ve makbuza yazar. Dokploy'daki imaj alanı `:production` işaretçisinden digest'e (`…@sha256:…`) geçer; `:production` insanların ve kurulumların okuyacağı işaretçi olarak kalır. Dış kurulumlar `vX.Y.Z` ya da `vX.Y.Z@sha256:…` çeker.
7. **Geri dönüş önceki sürümdür.** Geri almak, önceki `vX.Y.Z`'nin digest'ini yeniden production yapmaktır; yeniden derleme yoktur. Göçler genişleten–daraltan (expand/contract) kalıbında yazıldığı için önceki sürüm yeni şemada çalışır; çalışamıyorsa o değişiklik MAJOR'dur (karar 1) ve geri dönüş yolu Release notunda yazar.
8. **Değişiklik notu Conventional Commits'ten üretilir.** main'e squash'la giren her PR'ın başlığı Conventional Commits biçimindedir: İngilizce tür öneki, Türkçe açıklama (`feat(olaylar): …`, `fix: …`, kırıcı değişiklikte `!` ya da `BREAKING CHANGE:`). Ortak iş akışı PR başlığını denetler. Sihirbaz önceki etiketle M arasındaki commit'lerden notu bir araçla üretir (öneri: git-cliff; ayar ortak iş akışlarının yanında tek dosya) ve sürümü de aynı türlerden hesaplar: kırıcı → MAJOR, `feat` → MINOR, öbürü → PATCH. Biçime uymayan eski commit'ler notta "Diğer" başlığı altında listelenir. Servislerin değişiklik notu GitHub Release'tir; ayrı `CHANGELOG.md` tutulmaz.
9. **Derleme SBOM ve kaynak kanıtı (provenance) üretir; imza şimdilik yoktur.** main'deki tek derleme `docker/build-push-action`'da `sbom: true` ve `provenance: mode=max` ile koşar; ikisi GHCR'de imajın yanında durur. cosign imzası, onu doğrulayan bir adım (Dokploy ya da yayın sihirbazında `cosign verify`) gelince eklenir.
10. **Ortak paketler de SemVer'dir.**
    - **Go modülü:** `vX.Y.Z` git etiketi ve GitHub Release; proxy.golang.org public modülü kendiliğinden alır. Kararlı olana dek `v0.x`; `v2` ve sonrası Go'nun modül yolu kuralıyla (`/v2`).
    - **npm paketi:** npmjs'te (GitHub Packages değil: public paket bile orada kurulum için token ister), Changesets, trusted publishing (OIDC, kalıcı npm token'ı yok) ve provenance ile; `CHANGELOG.md`'yi Changesets yazar. skylcn-ui bu kalıbı kullanıyor.
    - Tüketiciler Dependabot'un gruplu PR'larıyla yükseltir (`github.com/skylab-kulubu/*`, `@skylab-kulubu/*`).
11. **İmajlar GHCR'de kalır; yansı yoktur.** Bütün ürün imajları GHCR'de public'tir ve kimliksiz çekilir. Docker Hub'ın kimliksiz çekme sınırı IP başına 6 saatte 100'dür ve ikinci bir kayıt defteri ikinci bir yayın yolu ve eşitleme hatası demektir. GHCR kesintisinde çalışan konteyner etkilenmez, yalnız yeni dağıtım bekler.
12. **Ortak iş akışları e-skylab'dadır.** Derleme (main), terfi (production), sürüm etiketi (Release) ve PR başlığı denetimi e-skylab `.github/workflows/` altında `workflow_call` iş akışlarıdır. Ürün depoları onları tam commit SHA'sıyla çağırır; Dependabot (github-actions) yükseltir.
13. **Kapsam.** Karar platform ekibinin ürünlerine uygulanır: core-backend (core imajı ve aynı depodan çıkan yardımcı imajlar aynı sürümü taşır), account-center, e-skylab-keycloak, skynotify-backend ve -frontend, skymail-backend ve -frontend, ileride ortak Go ve npm paketleri. e-skylab-keycloak'ta main GHCR'a imaj basmaz (ADR-0089 karar 1 ve 3): main CI'ının test ettiği aday production push'unda yayımlanır, sürüm etiketi bu imaja eklenir ve `sha-<7>` yalnız yayımlanan commit için vardır. Arayüz ürünlerinin (core-frontend, skylab-site, skylcn-ui) ve Forms ile inscribed'ın sahiplerine öneri olarak gider; onların depolarında iş akışı değişikliği sahibinin onayıyla yapılır.
14. **İmajlar iki platformludur: linux/amd64 ve linux/arm64.** main'deki tek derleme iki platform için yapılır ve tek bir OCI dizini (image index) olarak basılır; her etiket (`sha-<7>`, `vX.Y.Z`, `latest`, ortam etiketleri) bu dizini gösterir. Terfi ve sürüm etiketi dizini olduğu gibi taşır; bir platformu ayrı etiketlemez. Yayın sihirbazının ve iş akışlarının digest karşılaştırmaları dizin digest'iyle yapılır (SBOM ve provenance da dizine girer, karar 9). arm64 derlemesi emülasyonla değil, GitHub'ın arm64 koşucusunda yapılır; iki koşucunun çıktısı digest'le tek dizinde birleştirilir. Sunucu kendi platformunu dizinden seçer; Apple Silicon'da yerel kurulum emülasyonsuz çalışır.

## Consequences

- **ADR-0089:** yayın sihirbazının sonuna tek adım eklenir (karar 3). Karar 3'teki "imaj yeniden derlenmez, terfi eder" kuralı sürüm etiketine de uygulanır (karar 4). "main → `:latest`" satırı değişir: main `:sandbox` ve `sha-<7>` basar, `:latest` yayınla ilerler.
- **İş akışları:** core-backend `ghcr.yml`'nin `v*.*.*` dalı, SkyNotify ve SkyMail `release.yml`'lerinin semver satırları ve `release: published` tetiği yeniden derlemeyi bırakır; ortak iş akışına geçer. account-center ve core-frontend aday imaj adımlarını korur, `sha-<7>` ve sürüm etiketini ortak adımdan alır.
- **Dokploy:** `:latest` çeken bir uygulama varsa (sandbox ya da etkinlik uygulaması) `latest`'in anlamı değişmeden önce `:sandbox`'a geçirilir. production uygulamalarının imaj alanı digest'e geçer (karar 6); bunu yayın sihirbazı Dokploy API'siyle yazar.
- **GitHub:** sürüm etiketleri ve Release'ler değişmez olsun diye depolarda (ya da kuruluşta) GitHub'ın değişmez yayın (immutable releases) ayarı açılır. PR başlığı denetimi zorunlu durum denetimi olur.
- **Hızlı kurulum:** `deploy/quickstart` ürünler sürüm yayımladıkça varsayılan etiketlerini `vX.Y.Z`'ye geçirir, imajlar iki platformlu olunca `platform: linux/amd64` sabitini bırakır; README dış kurulumlara `vX.Y.Z` ya da `latest` önerir, `:sandbox` ve `:production`'ı önermez.
- **Eski etiketler:** skynotify-frontend'in v'siz `1.0.0` etiketi ve e-skylab-keycloak'ın `v26.7.4` etiketi olduğu gibi kalır; silinmez. e-skylab-keycloak'ın ilk ürün sürümü Release'te "en son" olarak açıkça işaretlenir.
- **CONTEXT.md:** yeni terim Version; Release tanımı sürüm etiketini anar.
- Repo repo uygulama sırası ve riskler ayrı bir planla yürür; bu ADR sırayı karara bağlamaz.

## Endüstri uygulamasıyla karşılaştırma

Karşılaştırılan: Semantic Versioning 2.0.0, Conventional Commits 1.0.0, The Twelve-Factor App (V. Build, release, run), Continuous Delivery'deki "bir kez derle, her yere dağıt" ilkesi, OCI Distribution Specification (etiket ve digest), Docker resmî imajlarının etiket düzeni, GitHub Releases ve değişmez yayınlar, SLSA kaynak kanıtı, Go modül sürümleme, npm trusted publishing.

**Uyanlar:**
- **SemVer 2.0 ve `v` önekli git etiketi** (karar 1): Go modüllerinin ve GitHub Releases'ın beklediği biçim.
- **Bir kez derle, terfi ettir** (karar 4): 12-factor'ün derleme ile yayını ayırması; sürüm, var olan yapıta verilen addır. Yeniden derleme, test edilen bayttan başka bir baytı yayımlamak olurdu.
- **Değişmez etiket, kayan işaretçi** (karar 5): Docker resmî imajlarındaki `1.2.3` / `1.2` / `1` / `latest` düzeni; `latest` son kararlı sürümdür.
- **Digest'le dağıtım** (karar 6): OCI'de etiket değişebilir, digest değişmez; Kubernetes belgeleri aynı imajın koştuğunu güvenceye almak için digest kullanmayı önerir.
- **Conventional Commits'ten sürüm ve not** (karar 8): semantic-release, git-cliff ve release-please'in ortak temeli.
- **Çok platformlu imaj dizini** (karar 14): Docker resmî imajları ve yaygın açık kaynak imajlar amd64 ve arm64'ü tek etiket altında, OCI image index olarak yayımlar; Docker'ın çok platformlu derleme rehberi derlemeyi platform başına koşuculara dağıtıp digest'le birleştirmeyi önerir.
- **SBOM ve SLSA kaynak kanıtı** (karar 9): BuildKit'in imajın yanına yazdığı SPDX SBOM ve in-toto provenance.
- **npm trusted publishing ve provenance, Go modül proxy'si** (karar 10).

**Sapmalar:**
1. **release-please ya da semantic-release'in kendisi kullanılmaz.** Bu araçlar sürümü main'e açtıkları bir PR'la ya da main'e her push'ta koyar. Bizde yayın, production dalına squash'lı bir commit ve insanın Mac'ten başlattığı tek komuttur (ADR-0089); sürümü o komut koyar. Hesap aynı kurallarla yapılır, yalnız yeri farklıdır.
2. **Git etiketi production dalındaki commit'e değil main'deki commit'e konur.** İkisinin ağacı aynıdır; main'deki commit hem imajın derlendiği yerdir hem de PR geçmişiyle bağlıdır. Hotfix'te etiket production'dadır (karar 2).
3. **İmaj etiketi git etiketiyle aynı adı taşır (`v1.2.3`).** Docker resmî imajları ve `docker/metadata-action`'ın varsayılanı `1.2.3`'tür (v'siz); Kubernetes ve Prometheus `v`'li kullanır. Tek ad seçildi: git'te, Release'te ve kayıt defterinde aynı dize.
4. ~~**İmza yok** (karar 9). Sigstore/cosign anahtarsız imza ucuzdur, ama doğrulayan bir adım yokken koruma sağlamaz. Doğrulama gelince eklenir.~~ *Kapandı (Yusuf, 2026-12-07): imzalı kaynak kanıtı (GitHub artifact attestation) ve terfide doğrulama; "imaj kanıtı" ekine bakın.*
5. **Servislerde `CHANGELOG.md` yok.** "Keep a Changelog" bir dosya önerir; bizde değişiklik notu GitHub Release'tir, çünkü yayın zaten orada adlanır ve dış kurulum oradan okur. Paketlerde Changesets dosyayı yazar.
6. **`sandbox` ve `production` kayan ortam etiketleri kalır.** Sektörde ortam, dağıtım aracının işidir ve kayıt defterinde ortam etiketi önerilmez. Bizde sihirbazlar ve Dokploy kancaları bu etiketlere dayanır; anlamları yalnız "bu ortamda koşan" olarak daraltıldı ve dış kurulumlara önerilmez.

## Considered Options

- **release-please:** main'e "sürüm PR'ı" açar, birleşince etiketler. production dalı ve sihirbaz akışıyla çakışır, iki yayın kapısı olurdu.
- **Etiket olayında yeniden derleme (bugünkü durum):** test edilen bayt yayımlanmaz; reddedildi.
- **Takvim sürümü (CalVer, `2026.12.4`):** yayın sıklığını anlatır, uyumluluğu anlatmaz; API ve olay tüketicileri için SemVer daha çok bilgi taşır.
- **v'siz imaj etiketi (`1.2.3`):** Docker resmî imajlarının düzeni; tek ad kuralı için seçilmedi (sapma 3).
- **Docker Hub ya da Quay yansısı:** ikinci yayın yolu; kimliksiz çekme sınırı ve eşitleme hatası; gerek yok (karar 11).
- **cosign imzası şimdi:** doğrulayan yok (sapma 4).
- **Her depoda kendi iş akışı:** bugünkü dört kopya `release.yml` ve üç ayrı etiket şeması bunun sonucudur; ortak iş akışı seçildi (karar 12).

## Kaynaklar

- Semantic Versioning 2.0.0 (§5 ve SSS "How do I know when to release 1.0.0?") — <https://semver.org/>
- Conventional Commits 1.0.0 — <https://www.conventionalcommits.org/en/v1.0.0/>
- The Twelve-Factor App, V. Build, release, run — <https://12factor.net/build-release-run>
- OCI Distribution Specification — <https://github.com/opencontainers/distribution-spec>
- Docker Hub kullanım sınırları — <https://docs.docker.com/docker-hub/usage/pulls/>
- GitHub, değişmez yayınlar — <https://docs.github.com/en/code-security/supply-chain-security/understanding-your-software-supply-chain/immutable-releases>
- Docker Build, SBOM ve provenance attestation'ları — <https://docs.docker.com/build/metadata/attestations/>
- Docker, çok platformlu derleme — <https://docs.docker.com/build/building/multi-platform/>
- SLSA — <https://slsa.dev/>
- Go modül sürümleme — <https://go.dev/doc/modules/version-numbers>
- npm trusted publishing — <https://docs.npmjs.com/trusted-publishers>
- git-cliff — <https://git-cliff.org/>

## Ek (2026-12-04): imaj taraması

Bağlamdaki 2026-12-04 incelemesi "SBOM, imza ve imaj taraması hiçbir iş akışında yok" dedi. Karar 9 SBOM'u ve imzayı karara bağladı; taramayı bağlamadı.

- **Karar:** imajlar ortak iş akışlarında Trivy ile taranır (Grype eşdeğer seçenekti; ikisi de açık kaynak). Sonuç SARIF olarak GitHub code scanning'e yüklenir. Tarama için ayrı derleme yapılmaz.
  - **Derlemede:** ortak derleme iş akışı (`ghcr-yayin.yml`, karar 12) main'deki derlemeden sonra imaj dizinini özetiyle tarar. Varsayılan açıktır.
  - **Haftalık:** `imaj-tarama.yml` ürün deposunun zamanlanmış koşusuyla `production` ve `latest` (son kararlı sürüm) etiketlerini yeniden tarar; olmayan etiket atlanır.
- **Sapmalar:**
  1. **Tarama yalnız raporlar, derlemeyi ve yayını kırmaz.** Sektörde düzeltmesi yayımlanmış CRITICAL bulguda hat kırılır. Gerekçe: bugünkü imajların bulgu tabanı bilinmeden eşik açılırsa yayınlar ilgisiz bulgularda durur. Kapanış: ürünlerin ilk haftalık taramaları temizlenince düzeltmesi yayımlanmış CRITICAL bulguda kırma eşiği açılır. Sahibi platform ekibi.
  2. **Yalnız linux/amd64 taranır ve yalnız HIGH ile CRITICAL raporlanır.** Gerekçe: production sunucusunun platformu amd64'tür; arm64 katmanları çoğunlukla aynı paketleri taşır. Kapanış: arm64'te koşan bir kurulum olunca ya da kırma eşiği açılınca iki platform taranır. Sahibi platform ekibi.

## Ek (2026-12-04): uygulama ve ilk sürümlerdeki sapmalar

Ortak iş akışları e-skylab `.github/workflows/` altında (karar 12): `ghcr-yayin.yml` (main'de iki platformlu tek derleme, production'da terfi), `surum-etiketi.yml` (Release'in commit'inin imajına sürüm etiketi), `pr-basligi.yml`, `imaj-tarama.yml`; not ayarı `.github/cliff.toml`. Uygulamada netleşen kurallar:

- **Terfi derlemeye düşmez.** production'daki ağaç main'in geçmişindeyse test edilmiş imaj (yeşil denetim + `sha-<7>`, ya da `tree-<ağaç>`) aranır; bulunamazsa iş açık hatayla durur. Yalnız main'in hiç görmediği ağaç (gerçek hotfix) derlenir. Kayıt defterindeki geçici bir hata "imaj yok" sayılmaz.
- **Değişmez etiketler korunur.** Var olan `sha-<7>` ya da `vX.Y.Z` yeniden yazılmaz; iş durur.
- **`sandbox` yalnız ileri gider.** Arka arkaya iki main push'unda eski koşu yenisinin etiketini geri almaz.
- **"Denendi" diyen etiket denetimi bekler.** Derleme testlerle paralel koşar; `sha-<7>` ve tam SHA yalnız commit'in adıdır, hemen basılır. `tree-<ağaç>`, `sandbox` ve hotfix'te `production` ancak o commit'in kendi denetiminde `gate` işi yeşilse ilerler. Denetim kırmızıysa hiçbiri oynamaz, Dokploy kancası çağrılmaz.
- **Etiket bayt bayt kopyadır.** Tek kaynaklı `imagetools create` dizini olduğu gibi kopyalar; `--prefer-index=false` eski tek manifestli bir imajın yeni bir dizine sarılıp başka özet almasını önler.
- **Eski etiket akışları kapatılır.** Ortak akışa geçmeden önceki commit'lerde etiketle yeniden derleyen iş akışı durur; ilk sürüm böyle bir commit'e konacaksa yayın sihirbazı o eski iş akışını kapatır ve sürüm etiketini main'den `workflow_dispatch` ile çağırır.
- **Keycloak'ın production imaj alanı da özete geçer** (karar 6, istisna yok): ürünün ilk sürümlü yayınında, öbür ürünler gibi yayın sihirbazı yazar.

**Sapmalar (karar 9 ve 14).** Her sapmanın sahibi platform ekibidir; kapanınca bu ekte "kapandı" diye işaretlenir.
1. **skynotify-backend `v1.3.0` tek platformlu ve SBOM'suz.**
   - Gerekçe: ilk sürüm, ortak iş akışından önce derlenmiş ve production'da koşan imaja konur; yeniden derlemek karar 4'e aykırı olurdu. O imaj yalnız linux/amd64'tür, SBOM ve provenance'ı yoktur.
   - Kapanış: ortak iş akışıyla main'de derlenen ilk skynotify-backend sürümü iki platformlu, SBOM ve provenance'lı yayımlanınca. `v1.3.0` değişmez etiket olduğu için o sürüm geriye dönük düzeltilmez.
2. **core-pdf-tools'ta linux/arm64 yok.**
   - Gerekçe: bağımlılıklarından birinin (opentype-sanitizer) Linux aarch64 için hazır paketi yayımlanmıyor; kaynaktan derlemek derleme aracı ve hash'le sabitlenmemiş derleme bağımlılıkları ister. Bu imaj linux/amd64 kalır; öbür core imajları iki platformludur ve aynı sürümü taşır.
   - Kapanış: bağımlılık aarch64 paketi yayımlayınca, ya da kaynaktan derleme bütün derleme bağımlılıkları hash'le sabitlenerek kurulunca. Bağımlılığın her yükseltme PR'ında aarch64 paketi olup olmadığına bakılır.
3. **account-center ve e-skylab-keycloak `v1.0.0` tek platformlu ve SBOM'suz.**
   - Gerekçe: test edilen bayt tek platformlu bir aday arşivdir; testlerin ve donanım anahtarı kanıtının makbuzları bu arşive bağlıdır. Arşivi iki platformlu yeniden derlemek test edilmemiş bayt yayımlamak olurdu.
   - Kapanış: aday iki platformlu üretilip (her platform kendi koşucusunda test edilir, çıktılar özetle tek dizinde birleşir) makbuzlar dizin özetine bağlanınca; SBOM ve provenance o derlemede üretilir. O ürünün sonraki sürümü bu adaydan çıkar.

**Ortak iş akışlarının sürümü (karar, karar 12'ye ek).** Ürün depoları ortak iş akışlarını tam commit SHA'sıyla çağırır (karar 12). Dependabot (github-actions) SHA sabitlemesini, SHA bir etikete karşılık geliyorsa son sürüm etiketine ilerletir ve aynı satırdaki `# vX.Y.Z` yorumunu günceller; SHA etiketsizse varsayılan dalın son commit'ine ilerletir. Etiketsiz düzende main'deki her değişiklik, yayımlanmamış ve kırıcı olanlar da, sürümsüz ve notsuz bir yükseltme PR'ı olur.
- e-skylab ortak iş akışları (`.github/workflows/` altındaki `workflow_call` iş akışları ve `.github/cliff.toml`) değiştiğinde `vX.Y.Z` etiketi ve aynı adlı GitHub Release alır; not git-cliff ile Conventional Commits'ten üretilir (karar 8). SemVer: bir girdinin ya da çıktının kalkması, zorunlu yeni girdi ya da davranışın kırılması MAJOR; yeni isteğe bağlı girdi MINOR; düzeltme PATCH.
- Çağıranlar `uses: skylab-kulubu/e-skylab/.github/workflows/<ad>.yml@<tam SHA> # vX.Y.Z` biçiminde sabitler; Dependabot yükseltme PR'ını açar.
- **İlk etiket `v2.0.0`'dır, `v1.0.0` değil.** Depoda eski Java monolitinden kalan bir sürüm serisi var (`v1.5.0`; `gateway/v1.x`, sonuncusu `gateway/v1.7.9` ve "en son" işaretli Release'i). Karar 1'deki kural burada da geçerlidir: yayımlanmış etiket yeniden kullanılmaz, seri devam eder. Yeni seri eskisinden büyük başlamazsa Dependabot çağıranları eski etikete "yükseltebilir". Depo içeriği eskisiyle uyumsuz olduğu için ilk sürüm MAJOR'dur. `v2.0.0` Release'i "en son" olarak işaretlenir; eski etiketler ve Release'ler silinmez.
- **Yapıldı (2026-12-04):** `v2.0.0` etiketi ve Release'i `8ba111c` commit'ine verildi, Release "en son" işaretli. Not aralığı ortak iş akışlarının ilk girişinden (#123) bu yanadır. Ürün depolarının `uses:` satırlarının `@<tam SHA> # v2.0.0` biçimine geçmesi her ürün deposunda ayrı iştir; o zamana dek etiketsiz tam SHA ile çağırırlar.

Kaynak: GitHub, Dependabot ile GitHub Actions sürümleri (SHA sabitlemesi ve sürüm yorumu) — <https://docs.github.com/en/code-security/dependabot/ecosystems-supported-by-dependabot/supported-ecosystems-and-repositories#github-actions>

## Ek (2026-12-05): ürünlere yayılım

Ortak iş akışları (`v2.0.0`) ürün depolarına `uses: …@<tam SHA> # v2.0.0` biçiminde girer. Her depoda `surum.yml`, `pr.yml`, `tarama.yml` ve Dependabot `github-actions` grubu vardır.

| Ürün | Derleme |
|---|---|
| skynotify-backend | `ghcr-yayin` (pilot, 2026-12-04) |
| yildizplace-backend | `ghcr-yayin`; testler ve imaj yoklaması `checks.yml`'de, `gate` işi eklendi |
| skymail-backend (+ Exchange işçisi) | `ghcr-yayin`; iki imaj aynı sürümü taşır |
| skymail-frontend, skynotify-frontend | `ghcr-yayin`; derleme kimliği argümanı commit SHA'sı |
| account-center | kendi aday derlemesi kalır; `publish` ve `promote` `sha-<7>` de basar, var olan `sha-<7>` taşınmaz, yayınlanan imaj taranır |
| core-backend (üç imaj) | `ghcr-yayin`, `agac-etiketi` kaynağıyla; ağacın test edildiğini bekleyen iş aynı kalır |
| e-skylab-keycloak | `release.yml` yalnız production push'unda koşar, `latest` ve sürüm etiketi basmaz; production commit'inin ve main geçmişindeki test edilmiş commit'in `sha-<7>`'sini basar |

İlk sürümler: skymail-backend, skymail-frontend, account-center, core-backend, e-skylab-keycloak ve yildizplace-backend `v1.0.0` (yildizplace-backend 2026-12-06'da aldı); skynotify-frontend `v1.2.0`. Bir ürün, yeni akışla derlenmiş bir commit'in production yayınında ilk sürümünü alır. Geçiş birleşmeden önce koşan bir yayının sürüm adımı eski akışın etiketleriyle çalışır; bu yüzden geçiş, o ürünün süren yayınının sürüm adımı bittikten sonra birleşir. İlk sürüme dek `latest` geçişten önceki son main imajında durur.

**Sapmalar (karar 9, 6 ve 14'e ek).** Sahibi platform ekibi; kapanınca bu ekte "kapandı" diye işaretlenir.
4. **skymail-exchange-worker yalnız linux/amd64.**
   - Gerekçe: Dockerfile PowerShell'in Linux x64 paketini tek SHA-256 ile indiriyor.
   - Kapanış: arm64 paketi de özetiyle sabitlenip hedef platforma göre seçilince.
5. **yildizplace-backend'in production imaj alanı `:production` etiketinde, dağıtım kancayla (karar 6).**
   - Gerekçe: ürünün yayın sihirbazı henüz özeti yazmıyor. Ürünün sandbox ortamı yok; `sandbox` etiketi yalnız main'i izler.
   - Kapanış: ilk sürümlü yayında sihirbaz özeti yazar, production kancası kalkar.
   - Durum (2026-12-06): `v1.0.0` yayını production imaj alanını özete yazdı; `ghcr.yml` production kancasını hâlâ çağırıyor. Kanca kalkınca kapanır.
6. **account-center'da `sandbox` etiketi yok.**
   - Gerekçe: ürünün sandbox ortamı yok; main imajı `main` ve `main-<7>` adlarıyla kalır, yayın sihirbazı bunları okur.
   - Kapanış: ürüne sandbox ortamı açılınca.
7. **e-skylab-keycloak'ta Keycloak'ın kendi sürümü imaj etiketinde (label) değil.**
   - Gerekçe: yalnız aday kaydında (sürüm dosyası) durur; aday derlemesi bu geçişte değişmedi.
   - Kapanış: aday derlemesine ayrı label girince (`org.opencontainers.image.version` ürünün sürümüne kalır).

yildizplace-frontend'in imaj hattı yoktur; bu ek onu kapsamaz. core-frontend için kalıp isteğe bağlıdır.

## Ek (2026-12-07): imaj kanıtı (artifact attestation) ve terfide doğrulama; sapma 4 kapanır

Karar (Yusuf, 2026-12-07; ADR-0105 karar 6: "Terfiden önce test edilmiş imajın kaynak kanıtı (GitHub artifact attestation) doğrulanır; tutmazsa terfi durur."). Karar 1–14 ve önceki ekler aynen geçerlidir. Karar 9'daki "cosign imzası, onu doğrulayan bir adım (…) gelince eklenir" kuralı bu ekle karşılanır: imza ayrı bir cosign imzası değil, GitHub artifact attestation'dır. Bu, Sigstore'un anahtarsız imzasıyla imzalanmış bir SLSA kaynak kanıtıdır (in-toto). İmzalayan kimlik, derleyen iş akışıdır.

1. **Her ürün imajının yayımlanan özeti kanıt alır.**
   - **Ortak derleme:** `ghcr-yayin.yml`'nin `kanit` işi, main'de (ve gerçek hotfix'te production'da) basılan dizin özetine `actions/attest-build-provenance` ile kanıt basar. İki platform tek öznededir: dizin özeti. Kanıt GitHub'ın attestation deposunda ve kayıt defterinde, imajın yanında durur. Kanıtın kaynak deposu çağıran üründür, imzalayanı ortak iş akışıdır. Bu yüzden çağıran imaj işine `id-token: write` ve `attestations: write` verir.
   - **Ortak iş akışlarının sürümü:** bu değişiklik `v3.0.0`'dır. Yeni izin vermeyen çağıranın koşusu açılışta düştüğü için MAJOR'dur.
   - **Kendi aday derlemesi olan ürünler** (account-center, core-frontend) yayımladıkları özete kendi iş akışlarında kanıt basar.
   - **e-skylab-keycloak:** CI, test edilen aday arşive kanıt basar; `release.yml` yayımladığı imajın özetine ayrıca kanıt basar. Bu değişiklik Keycloak'ın yayın sırasını bekler (aşağıdaki durum satırı).
2. **Terfi kanıtı doğrular, tutmazsa durur.** Production terfisi, test edilmiş özeti taşımadan önce `gh attestation verify` koşar.
   - Doğrulanan özellikler şunlardır: kaynak deposu ürünün kendisidir, kaynak dalı main'dir, gate'li yolda kaynak commit'i test edilen commit'tir. İmzalayan beklenen iş akışıdır ve imza GitHub'ın kendi koşucusunda atılmıştır (`--deny-self-hosted-runners`).
   - Özet bir kez çözülür; terfi doğrulanan özetten yapılır.
   - Doğrulama tutmazsa iş durur. Terfi olmaz, derlemeye de düşülmez (ek 2026-12-04: "terfi derlemeye düşmez").
   - Keycloak'ın yayını, geçtikten sonra, test edilmiş aday arşivinin kanıtını doğrulamadan paketlemez.
3. **Geçiş.**
   - Bir ürünün production terfisi, production ağacındaki iş akışı sürümüyle koşar.
   - Ürünün `v3.0.0`'a geçen commit'i ağacı değiştirir. O ağacın main imajı yeni sürümle derlenir ve kanıtlıdır.
   - Kanıtsız eski imajlar yeni akışla terfi etmez; yeni bir main derlemesi gerekir.
   - Ürünler geçene dek o ürünün terfisi doğrulamasız koşar; bu, ADR-0105 sapma 10'daki geçiş sapmasıdır.
   - Durum (2026-12-07): kanıt basma ve doğrulama e-skylab api-docs, account-center ve core-frontend'in main'inde; bu ürünlerin production terfisi doğrulamayı ilk yayınlarından sonra yapar. Ortak akıştaki altı ürün (core-backend, skymail-backend, skymail-frontend, skynotify-backend, skynotify-frontend, yildizplace-backend) `v3.0.0`'a geçiş PR'larıyla geçer. e-skylab-keycloak'ın değişikliği kendi yayın sırasını bekler. Hepsi geçince bu satır güncellenir.

**Endüstri uygulamasıyla karşılaştırma (bu ek).**
- **Uyanlar:**
  - SLSA kaynak kanıtı, Sigstore anahtarsız imza ve kanıtın kayıt defterinde imajın yanında durması.
  - GitHub'ın belgesine göre artifact attestation SLSA v1.0 Build Level 2'yi sağlar. Derleme de imza da ortak, yeniden kullanılan iş akışında koşar; çağıran ürün deposu derlemenin girdilerini (Dockerfile, bağlam, derleme argümanları) verir; derleme ve imza adımları, ürünün sabitlediği e-skylab sürümünden gelir. GitHub, derleme sürecini çağırandan ayıran bu yalıtımı Build Level 3'ün yolu olarak anlatır.
  - Doğrulama imzalayan iş akışını ve kaynak deposunu birlikte bağlar. Yalnız `--repo` yetmez, çünkü yeniden kullanılan iş akışı başka bir depodadır.
- **Sapmalar:**
  1. **Doğrulama çalıştırma anında değil, terfide yapılır.**
     - Sektörde Kubernetes'te kabul denetleyicisi (Sigstore policy-controller, Kyverno), imajı her çalıştırmada da doğrular.
     - Gerekçe: Dokploy'da kabul denetimi yok. Production imaj alanı terfi edilen özete sabittir (karar 6); dağıtılan bayt doğrulanan bayttır.
     - Kapanış: ADR-0105'in yayın ajanı dağıtımdan önce aynı doğrulamayı yapınca. Sahibi platform ekibi.
  2. **Ortak iş akışını ya da kendi kanıt adımını kullanmayan imajlar kanıt almaz.** Örnekler: Forms (forms-backend, forms-frontend), skylab-site ve etkinlik uygulamaları. Bunlar kendi iş akışlarıyla derlenir.
     - Kapanış: bu depolar ortak iş akışına geçince ya da kendi akışlarına aynı adımı ekleyince. Sahibi platform ekibi.
  3. **Doğrulama imzalayan iş akışının yolunu bağlar, sürümünü bağlamaz.** e-skylab'ın herhangi bir commit'indeki `ghcr-yayin.yml`'nin imzası geçer; ağaç etiketiyle bulunan imajda (core-backend) kaynak commit de bağlanmaz.
     - Gerekçe: ürünler e-skylab'ı tam SHA'yla sabitler ve main'e yalnız PR'la girer; sürüm bağlamak her yükseltmede beklenen özetin de taşınmasını ister.
     - Kapanış: terfi, imzalayanın ref'ini (`vX.Y.Z` etiketi) ve ağaç etiketli imajın commit'ini de doğrulayınca. Sahibi platform ekibi.

Kaynaklar:
- GitHub, artifact attestation'lar — <https://docs.github.com/en/actions/concepts/security/artifact-attestations>
- GitHub, yeniden kullanılan iş akışlarıyla SLSA v1 Build Level 3 — <https://docs.github.com/en/actions/how-tos/secure-your-work/use-artifact-attestations/increase-security-rating>
- `gh attestation verify` — <https://cli.github.com/manual/gh_attestation_verify>
- SLSA — <https://slsa.dev/>
