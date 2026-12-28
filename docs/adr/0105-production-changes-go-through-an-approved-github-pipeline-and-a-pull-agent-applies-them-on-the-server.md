---
status: accepted
---

# Production'a giden her değişiklik onaylı bir GitHub hattından geçer: onay GitHub ortamında insanın düğmesidir, sunucu işini dışarıya kapı açmadan çeken bir yayın ajanı yapar; Dokploy, Cloudflare ve sunucu ayarları depoda koddur, uygulamadan önce planı görülür ve her gece drift denetlenir

_Güncelleme (2026-12-08): ürünleri tek onayla production'a çıkaran iş akışının adı "yayın treni" yerine "toplu yayın" oldu (kodda `toplu`). Hiçbir karar değişmedi, yalnız ad değişti. Ayrıntı en alttaki ekte._

_Güncelleme (2026-12-28): karar 5'te ajanın OpenBao'dan okudukları arasından dört ürünün (core-backend, skymail-backend, skynotify-backend, account-center) veritabanı sahip rolü kimlikleri çıktı; bu kimlik hiçbir yerde saklanmaz, ajan onu yalnız göç işi için kısa süreli üretip siler ([ADR-0050 eki](0050-secrets-rotate-nightly-and-database-logins-alternate.md#ek-2026-12-28))._

ADR-0089 yayının nasıl yapıldığını yazdı: main kendiliğinden sandbox'a gider, production'a aynı ağacın imajı squash'lı production dalıyla terfi eder, yayını insan Mac'ten tek komutla başlatır. O ADR iki şeyi bilinçli sapma olarak bıraktı: GitOps yok (sapma 3), değişiklik kaydı yok (sapma 5). GitHub Environments onayını da kullanmadı (karar 7), çünkü yayının yarısı sunucudadır ve sunucu anahtarı Actions'a verilmez.

Bugünkü durum (2026-12-07):
- Her yayın bir sihirbazdır ve bir öncekinin kopyasıdır. `ops/wizards/` altında 130 yayın sihirbazı, yaklaşık 320 bin satır var. Aralık'ın ilk haftasındaki 105 tek-komut koşusunun 33'ü DUR'la bitti; DUR'ların çoğu ürünün değil, o yayın için yeni yazılmış sihirbazın hatasıydı. SRE'nin "toil" dediği iş budur.
- Yayını yalnız bir kişi, kendi Mac'inden, parolalı SSH anahtarı ve sudo ile yapabilir.
- Dokploy'un istenen durumu (ortam satırları, ağlar, bağlar, Swarm ayarları, imaj alanı) kendi veritabanındadır. Bir ayarın ne olması gerektiği yalnız onu değiştiren sihirbazın başlığında yazar. Cloudflare kayıtları ve sunucudaki systemd birimleri, betikler ve ayar dosyaları da sihirbazla değişir.
- Kuruluş GitHub Free planında. Free planda zorunlu onaylayıcı (required reviewers) yalnız public depolarda vardır; özel depoda ortam sırları da yoktur. Ürün depoları public'tir; GitHub, public depolarda self-hosted runner kullanılmamasını söyler.
- OpenBao ve Dokploy API yalnız iç ağdan erişilir (ADR-0049); sunucuya gelen tek yönetim yolu SSH'tır.

Karar (Yusuf, 2026-12-07: "bu sapmaların hepsini düzeltelim sektöre tam uyumlu yapalım … sihirbaz olayını da yavaştan bitirelim, otomatik hat olmalı"):

## Karar

1. **Production'a giden her değişiklik onaylı bir hattan geçer (Continuous Delivery).** Ürün yayını da platform ayarı da GitHub Actions'ta bir koşu olarak başlar, insan onayını bekler, sonra uygulanır. Mac'ten SSH ve sudo ile yayın normal yol olmaktan çıkar; sihirbaz acil durum yedeği olarak kalır (karar 11).

2. **Onay, GitHub ortamında insanın düğmesidir.** Onay kapıları yeni public `skylab-infra` deposunun ortamlarındadır: `production` (ürün yayını), `production-keycloak` (Keycloak yayını), `production-config` (platform ayarı). Zorunlu onaylayıcı Yusuf'tur; dağıtım dalı yalnız `main`.
   - Onay GitHub arayüzünde insanın tıklamasıdır; bekleyen dağıtım API'yle onaylanmaz.
   - Platform deposunda yöneticinin korumayı atlaması kapalıdır; `pull_request_target` kullanılmaz; Action'lar tam commit SHA'sıyla sabitlenir. Onaylayıcı listesi ve trenin iş akışı yolu ajan sürümüne gömülüdür; depodaki bir dosyayı değiştirmek onları değiştirmez.
   - Onay ekranı (iş özeti) şunları yazar: ürünler, kaynak commit ve ağaç, PR listesi ve her PR'ı kimin yazıp birleştirdiği, bu yayına girmeyen PR'lar, göçler (dosya özeti ve lint sonucu), test edilmiş imaj özeti, kapı sonuçları, beklenen kesinti, geri alma planı.
   - Depo public'tir, çünkü Free planda onay kapısı yalnız public depoda çalışır. Altyapının istenen durumu (uygulama adları, alan adları, birimler) böylece herkese açık olur. Depoda sır, IP, kişisel veri ya da hukuki gerekçe yazılmaz. Sır değerleri OpenBao'da kalır, depoda yalnız referans durur. Sır olmayan ama açık da olmaması gereken değerler (köken adresi, uyarı alıcısı, IP aralıkları) OpenBao'da ya da sunucudaki yerel bir değişken dosyasında durur; plan özetinde maskelenir. CI bunu tarar.

3. **Ürün yayınını "yayın treni" yapar.** Platform deposunun tek iş akışı bir ya da birkaç ürünü tek onayla yayınlar (bugünkü toplu yayın gibi).
   - Onaydan önce GitHub tarafındaki bütün kapılar koşar ve sonuç bir plan dosyasına (`plan.json`) yazılır: kaynak sabitlenir; aralıktaki her PR denetlenir; göçler listelenir; main CI'ı ve test edilmiş imaj aranır; sandbox sağlığı, ürünler arası bağımlılıklar ve production'ın main geçmişinde olduğu denetlenir.
   - Onaydan sonra aynı değerler yeniden okunur; arada değişen her şey DUR'dur (production başı, GHCR `:production` özeti, test edilmiş özet, planın özeti).
   - Birleştirme ve terfi ADR-0089'daki gibidir: ağacı kaynağın ağacı olan tek commit, `gate`, `--match-head-commit` ile squash, derleme olmadan terfi, GHCR `:production` = test edilmiş özet. Bir ürün düşerse sonrakiler birleştirilmez.
   - Tren ürün depolarına kendi GitHub App'iyle yazar. App'in itişi production push iş akışlarını tetikler (GITHUB_TOKEN'ın itişi tetiklemez). App'in özel anahtarı ortam sırrıdır; yalnız onaylanmış işe açılır.
   - Sürüm etiketi ve GitHub Release (ADR-0103) sunucudaki uygulama başarıyla bitince trenin son adımıdır.

4. **Sunucu işini sunucudaki yayın ajanı yapar; ajan çeker.** Ajan sunucuda bir systemd servisidir; yalnız dışarıya HTTPS açar (GitHub API, GHCR, Cloudflare API, R2). Sunucuya yeni bir gelen yol açılmaz; OpenBao ve Dokploy API iç ağda kalır.
   - Ajan, trenin onaydan sonra açtığı GitHub Deployment kaydını çeker. Onayı API'den doğrular: koşunun onay geçmişinde ortam ve onaylayan; koşunun iş akışı, commit'i ve denemesi; plan dosyasının onaydan önce yüklendiği ve özetinin kayıttaki özetle aynı olduğu. Dağıttığı özet, plandaki test edilmiş özettir.
   - Ajan kendi sürümlü kodunu koşar. Kod platform deposunda bir kez derlenir, kanıtıyla (artifact attestation) yayımlanır, kurulurken doğrulanır. Ajan depodaki bir betiği koşmaz; tek istisna onaylı tek seferlik görevdir. Ayar motorları (OpenTofu, Ansible, Keycloak uzlaştırıcıları) depodaki dosyaları yorumlar. Bu yüzden onay ekranındaki plan birleşmiş main commit'inde, onaydan önce hesaplanır. PR sırasında sunucuda yalnız OpenTofu planı koşar: yalnız ekibin aynı depodaki dallarından, root olmayan kısıtlı bir systemd biriminde, salt okur kimlikle ve yalnız gereken adreslere açık ağla. Çatal PR'ı sunucuda hiç planlanmaz; öbür motorların PR denetimi CI'dadır. Dosya okuyan, dış adres çağıran ya da komut koşan yapılar (mutlak yollu dosya işlevleri, `external` ve `http` veri kaynakları, provisioner'lar, sağlayıcı adresinin değişmesi, Ansible'ın pipe, url ve file lookup'ları) CI'da reddedilir. Sağlayıcılar yalnız yerel aynadan, özetle doğrulanarak gelir.
   - Ajan sonucu Deployment durumu ve check run özeti olarak GitHub'a yazar. Depo public olduğu için GitHub'a yalnız izin verilmiş özet satırları gider; tam günlük sunucuda 0600 dosyadadır.
   - Self-hosted runner kullanılmaz (bkz. sapma 2).

5. **Kimlikler kısa ömürlüdür ve en az yetkilidir.**
   - Tren ve ajan ayrı GitHub App'leridir. Trenin App'i ürün depolarına yazar ve production ruleset'lerini atlar; ajanın App'i yalnız Deployment durumu, check run ve drift issue'su yazar, ürün depolarına yazamaz. İkisi de bir saatlik kurulum token'ı kullanır; kalıcı kişisel token yoktur.
   - Ajan OpenBao'ya kendi AppRole'üyle, kısa ömürlü token'la girer. Okuyabildiği şeyler şunlardır: Dokploy anahtarı, Cloudflare anahtarı, Keycloak uzlaştırıcı kimliklerinin sırları, göç işi için ürünlerin veritabanı sahip rolü kimlikleri (yalnız göç işinin kabına verilir, uygulamaya verilmez) ve OpenTofu state'ini şifreleyen transit anahtarı. Politika yazamaz.
   - Ajan root olarak koşar (docker ve Postgres erişimi bunu gerektirir). Güvenlik sınırı ajanın sabit kodu ve onay doğrulamasıdır.
   - GHCR anonim çekilir; Dokploy GHCR'ye giriş yapmaz.

6. **Sihirbazların güvenlik kapıları hattın adımlarıdır.** Bugünkü her kapının hattaki karşılığı ayrı uygulama planının kapı tablosunda tek tek yazar. İlkeler şunlardır:
   - Kaynak koşunun başında tam SHA'ya sabitlenir. Onay o kaynağa ve o plana verilir. Test edilen özet, terfi eden özet ve koşan özet aynıdır.
   - Ürünler arası bağımlılık, sağlayan değişiklik production'da koşmaya başladıysa karşılanmış sayılır: sağlayanı içeren yayının kaydı başarılıdır ya da sağlayanı içeren `vX.Y.Z` Release'i vardır (Release yalnız koşan özet doğrulandıktan sonra açılır). Yalnız production dalına girmiş olması yetmez.
   - Her yeni göç PR'da lint'ten geçer, kilit ve geri dönüş açısından incelenir (inceleme PR'da etiketle görünür) ve birleştikten sonra değişmez. Ajan göçten önce kilit ve uzun işlem kapısına bakar, veritabanının şifreli dökümünü alır, göçten sonra şema sürümünü doğrular. Bu yayında gitmemesi gereken göç DUR'dur.
   - Göç, uygulama açılırken değil, ajanın dağıtım öncesi göç işinde koşar: yeni imajın göç komutu veritabanının sahip rolüyle çalışır, uygulama yalnız okuyup yazan kendi rolüyle açılır (sahip ve uygulama rolünün ayrımı ADR-0050'ye ek olarak yazılır). Ürünler bu düzene geçene dek göç bugünkü gibi açılışta koşar.
   - Terfiden önce test edilmiş imajın kaynak kanıtı (GitHub artifact attestation) doğrulanır; tutmazsa terfi durur.
   - Başkasının birleştirdiği ya da yazdığı PR, sahibi "yayına hazır" etiketini koymadan trene girmez; etiketi kimin koyduğu da denetlenir. "Yayın engeli" etiketli PR aralıktaysa tren DUR der.
   - Gece rotasyonu, gece yedeği ya da aylık bakım işi koşarken ajan bekler. Yayın için saat penceresi yoktur; aylık bakım penceresi yayın penceresi değildir.
   - Aynı anda tek yayın vardır: GitHub'da ortam başına tek koşu, sunucuda sihirbazlarla ortak tek kilit. Ortak kilit, hat ilk kez yazmadan önce sihirbaz tarafına da eklenir.
   - Saatler sonra koşması gereken doğrulamalar (ör. ilk gerçek olaydan sonra) ajanın zamanladığı salt okur adımlardır ve aynı kayda yazılır.
   - Planlı adımda soru yoktur. Sapmada hat sormadan durur, nedeni ve geri alma yolunu yazar.

7. **Platform ayarları koddur ve aynı sözleşmeyle uygulanır.** İstenen durum platform deposundadır:
   - Dokploy ve Cloudflare (DNS kayıtları, proxy, kurallar): OpenTofu.
   - Sunucudaki systemd birimleri, betikler, Traefik dinamik dosyaları ve öbür ayar dosyaları: Ansible, sunucuda yerel bağlantıyla.
   - Keycloak realm'i, RabbitMQ tanımları ve OpenBao politikaları: ürünlerin kendi uzlaştırıcıları (Keycloak `config/` uzlaştırıcıları, RabbitMQ tanım dosyaları, OpenBao politika listesi).

   Sözleşme her motor için aynıdır. PR'da CI denetler; OpenTofu için ajan PR planını da kısıtlı birimde hesaplar ve PR'a yazar (karar 4). PR birleşince ajan main commit'inde asıl planı hesaplar ve onay ekranına yazar; sonra `production-config` onayı beklenir. Onaydan sonra ajan planı yeniden hesaplar. Onaylanan planla değerleri dahil aynıysa uygular, değilse durur. Uygulamadan önce canlı ayarın bir kopyasını saklar. Uygulamadan sonra plan boş olmalıdır. Geri almak `git revert` ve aynı akıştır.
   - Dokploy uygulamasının imaj alanının sahibi yayın trenidir; OpenTofu o alanı yok sayar (`ignore_changes`). İkisi çekişmez.
   - OpenTofu state'i, OpenTofu'nun kendi şifrelemesiyle ve OpenBao transit anahtarıyla şifrelenir.
   - Dokploy'un resmî bir IaC aracı yoktur. Dokploy'un kendi araçları API'si ve buyurucu CLI'ıdır; ikisinde de plan ya da state yoktur. Topluluk sağlayıcısı (`ahmedali6/dokploy`) önce yalnız okuyarak denenir: bütün uygulamalar içe aktarılır, plan sıfır fark vermelidir. Vermezse sağlayıcıya katkı yapılır ya da sağlayıcı kuruluşa çatallanır. O da olmazsa aynı sözleşmeyle ajanın kendi Dokploy uzlaştırıcısı kullanılır.
   - Forms'un Dokploy uygulamaları sahibi katılmadıkça yönetilmez.

8. **Drift her gece denetlenir.** Ajan bütün motorlarda planı ya da kuru koşuyu çalıştırır. Bir fark çıkarsa platform deposunda bir issue açılır (motor ve kaynak adıyla, değer olmadan) ve Yusuf'a posta gider. İlk aşamada ajan farkı kendiliğinden geri almaz.

9. **Doğrulama düşerse geri dönüş önceki özettir.**
   - Göçsüz yayında ajan sorunlu ürünü yayın öncesi özete kendisi döndürür, doğrular ve yayını başarısız diye kaydeder.
   - Göçlü yayında ajan durur, geri alma planını yazar ve Yusuf'a haber verir. Ürün dağıtım öncesi göç işine geçince (uygulama göç kipi kapalı açılır) ya da göç motoru eski imajın yeni şema sürümünde açılmasını garanti edince, genişletme göçü olan yayında da kendiliğinden döner.
   - production dalının ağaç eşitliği onaylı bir "geri alma treni"yle geri gelir (ADR-0089 karar 5, ADR-0103 karar 7).
   - Yedekten dönüş planlı değildir; insanın kararıdır.

10. **Değişiklik kaydı GitHub'dadır.** Her yayın ve her ayar uygulaması bir GitHub Deployment kaydıdır; durumu ve özeti oradadır. Ürün sürümü GitHub Release'tir (ADR-0103). DORA'nın dört ölçütü bu kayıtlardan hesaplanır.

11. **Sihirbaz yavaş yavaş biter.**
    - Her aşamada o ürünün son sihirbazı bir süre yedek kalır. İmaj alanı özet modeli aynı olduğu için, yarım iş yoksa (yayın hiç başlamadı ya da tam bitti) sihirbaz normal yayın yapabilir.
    - Hat yarıda kalırsa (terfi oldu, sunucuda uygulanmadı) bir kurtarma sihirbazı ajanın kaydını okuyup işi ya tamamlar ya da yayın öncesi özete döner.
    - Hat bir ürünü birkaç kez başarıyla yayınlayınca o ürün için yeni kopya sihirbaz yazılmaz.
    - İnsanın yapması gereken işler sihirbazda kalır, ama aynı plan ve uygula sözleşmesiyle: OpenBao politika uygulaması, PKI kurulumu, yeni sağlayıcı token'ı, App anahtarı yenileme, etkileşimli tek seferlik geçişler.
    - Sırası: önce veritabanı olmayan ve sandbox'ı olan bir ön yüz (skymail-frontend) pilot olur. Sonra öbür göçsüz ön yüzler, göçlü ürünler, Dokploy, Cloudflare ve sunucu ayarları gelir. En son Keycloak ve OpenBao.
    - Hiçbir göçlü ürün hatta girmeden önce göç dosyalarının değişmediğini CI denetler; bugün bu korumayı yalnız sihirbaz yapıyor.

12. **Touch ID kapısı korunur.** e-skylab-keycloak `release.yml`'nin denetimi (onaylı commit = production birleşme SHA'sı, kanıt bağlantısı, yüzey `touch-id`) aynen koşar.
    - Değişkenleri ve kanıt yorumunu tren yazar. Yorum şunları söyler: tam SHA, giriş yüzeyi değişti mi, WebAuthn kodu değişti mi, son fiziksel test ne zamandı, CI'daki sanal doğrulayıcı neyi kapsıyor.
    - Keycloak treni `production-keycloak` onayını bekler. Onay bu metin görülerek verilir. (e-skylab-keycloak'taki `keycloak-production` ortamı Touch ID değişkenlerinin yeri olarak kalır.)
    - Fiziksel Touch ID testi kimseye ayrıca sorulmaz.

## Consequences

- **ADR-0089:** karar 6'nın "yayını insan Mac'ten tek komutla başlatır" yolu acil durum yedeğine iner. Karar 7'nin yerini bu ADR'nin karar 2'si alır. Sapma 5 (değişiklik kaydı yok) kapanır. Sapma 3 (GitOps yok) platform ayarlarında kapanır; ürün yayınında kalan kısmı bu ADR'nin sapma 5'idir. Sapma 2 (canary yok) aynen kalır.
- **ADR-0103:** karar 3'teki "etiketi ve Release'i yayın sihirbazı açar" kuralını, sihirbazın yerine tren uygular. Karar 6'daki imaj alanının özete yazılmasını ajan yapar. Ortak `surum-etiketi.yml` aynen kullanılır. Bütün ürün imajları artifact attestation alır ve terfide doğrulanır; ADR-0103 sapma 4 bununla kapanır (ADR-0103 eki).
- **ADR-0050:** veritabanında sahip rolü ile uygulama rolü ayrılır; göçü sahip rolüyle ajanın göç işi koşar (ADR-0050 eki).
- **ADR-0049:** production kancaları kalkar: CI çağrıları silinir, bir yayın kancasız sorunsuz geçince kanca sırları GitHub'dan silinir ve kancalar Dokploy'da kapatılır; production geçişi Dokploy API'siyle yapılır (hat geldiğinde ajan, öncesinde sihirbaz). Sandbox kancaları kalır; sandbox dağıtımı da ajana geçerse onlar da kalkar. GitHub tarafında kalan sırlar şunlardır: trenin App anahtarı (ortam sırrı) ve sandbox kancaları.
- **GitHub:** yeni public `skylab-infra` deposu ve onun üç ortamı açılır. Kuruluşa iki GitHub App kurulur. Ürün depolarına üç etiket eklenir (`yayina-hazir`, `yayin-engeli`, `goc-incelendi`). PR gövdesinin "Bağımlılık", "Keycloak rolü" ve "Ayar" satırları belli bir biçimde yazılır ve CI'da denetlenir.
- **Ürün depoları:** göç dosyaları için lint ve değişmezlik denetimi ortak iş akışına girer. Her ürüne yalnız göç koşan bir giriş noktası eklenir (dağıtım öncesi göç işi için). Ürün bu düzene geçene ya da golang-migrate kullanan üründe eski imaj daha yeni bir şema sürümünde açılabilene dek göçlü yayın kendiliğinden geri dönmez (karar 9).
- **Keycloak:** core-roles adımı ve realm uzlaştırması master yöneticisinin girişi yerine realm başına bir uzlaştırıcı kimliğiyle koşar; her kimlik yalnız kendi realm'ini yönetir ve master'a yazamaz. Realm'e dokunan her PR, beklenen uzlaştırma satırlarını bir dosyada taşır. Ajan eski imajla kuru koşar; çıktı PR'ların beklenen satırlarının birleşimi olmalıdır.
- **CONTEXT.md:** Release tanımı onaylı hattı anar; yeni terim Deploy agent.
- Uygulama sırası, biletler ve bugünkü her kapının hattaki karşılığı ayrı bir uygulama planında yazılıdır; bu ADR sırayı bağlamaz.

## Endüstri uygulamasıyla karşılaştırma

Karşılaştırılan: Continuous Delivery (onaylı production kapısı), GitHub Environments ve deployment protection rules, GitHub Deployments API, GitHub'ın self-hosted runner güvenlik rehberi, GitHub Actions OIDC, OpenGitOps ilkeleri, Argo CD ve Flux'ın çekme modeli, OpenTofu ve Terraform (plan/apply, state şifreleme, `ignore_changes`), Ansible (`ansible-pull`, check kipi), Google SRE (release engineering, toil), DORA dört ölçütü, genişletme–daraltma göçleri.

**Uyanlar:**
- **Onaylı Continuous Delivery** (karar 1, 2). Her değişiklik bir hattan geçer; production'a geçiş insanın onayıyla olur. Onay GitHub Environments'ın zorunlu onaylayıcısıdır.
- **Bir kez derle, terfi ettir; özetle dağıt** (karar 3, ADR-0089 ve ADR-0103 aynen).
- **GitOps ilkeleri, platform ayarlarında** (karar 4, 7, 8). Ayarların istenen durumu bildirimsel ve sürümlüdür (Git). Ajan onu kendisi çeker ve canlıyla karşılaştırır. Çekme modeli Argo CD'nin ve Flux'ın modelidir. GitHub Deployments API dışarıdaki bir dağıtıcının kaydı alıp durumu yazması için tasarlanmıştır. Ürün yayınında ve sürekli uzlaştırmada uyum kısmidir (sapma 5).
- **Gelen kapı yok, kısa ömürlü kimlik** (karar 4, 5). Ajan yalnız dışarıya bağlanır. GitHub App kurulum token'ı bir saatte biter, OpenBao token'ı dakikalar içinde.
- **IaC: plan, onay, aynı planın uygulanması, sonra boş plan** (karar 7). Terraform ve OpenTofu'nun kaydedilmiş planla uygulama kalıbıdır. State şifrelidir; imaj alanını CD aracına bırakmak için `ignore_changes` kullanılır.
- **Sunucu ayarı için yapılandırma yönetimi** (karar 7). Ansible'ın yerel bağlantısı, `--check --diff` ile plan.
- **Değişiklik kaydı ve DORA ölçütleri** (karar 10). Dağıtım sıklığı, değişiklik süresi, başarısız değişiklik oranı ve geri dönüş süresi Deployment kayıtlarından hesaplanır.
- **Doğrulama düşünce otomatik geri dönüş** (karar 9). SRE release engineering; geri dönüş aynı imajla.
- **Göç güvenliği** (karar 6). Genişletme–daraltma göçleri, lint, kilit zaman aşımı, göçten önce yedek.
- **Toil'in azalması** (karar 11). Yayın başına kopya betik yerine tek, testli bir hat.

**Sapmalar:**
1. **Hazır bir GitOps denetleyicisi (Argo CD, Flux) kullanılmaz.** İkisi de Kubernetes ister; Dokploy'un GitOps desteği yoktur. Yerine çekme modeliyle çalışan küçük bir ajan yazılır. Bakımı bizdedir; testleri platform deposundadır.
2. **Self-hosted runner kullanılmaz.** Sektörde sık görülen yol, sunucuya bir runner koyup dağıtımı Actions'tan yapmaktır. Ama ürün depolarımız public'tir ve GitHub public depolarda self-hosted runner kullanılmamasını söyler. Özel bir depoda runner olsaydı da Free planda o depoda onay kapısı olmazdı. Çekme modeli aynı onayı sunucuya gelen yol açmadan sağlar.
3. **Dokploy için resmî bir Terraform/OpenTofu sağlayıcısı yok; topluluk sağlayıcısı kullanılır.** Sürümü sabitlenir. Önce yalnız okuyarak sıfır farkla denenir; yetmezse sağlayıcıya katkı yapılır, kuruluşa çatallanır ya da aynı sözleşmeyle kendi uzlaştırıcımız yazılır (karar 7).
4. **GitHub Actions OIDC ile OpenBao'ya giriş yok.** Sektörde Vault ya da OpenBao'ya Actions OIDC'siyle (JWT auth) girilir. Bizde OpenBao iç ağdadır (ADR-0049) ve dışarıdan gelen yol yoktur; yön terstir, ajan GitHub'a gider. Kısa ömür App token'ıyla ve AppRole'le sağlanır.
5. **GitOps kısmidir.** Ürünün koşan imaj özeti Git'te bildirimsel bir dosyada değil, onaylı Deployment kaydında ve Release'te durur. Uzlaştırma sürekli değil, her gecedir ve ilk aşamada yalnız rapor eder; Argo CD'nin "self-heal"i gibi kendiliğinden düzeltme kapalıdır, kaynak sınıfı bazında sonra açılır.
6. **Kök güven işleri insan başlatır.** OpenBao politika uygulaması, PKI, yeni RabbitMQ kullanıcısı için parola üretimi ve GitHub yönetici ayarları ajana verilmez; plan ve drift ise otomatiktir. Gerekçe: dağıtım kimliği kendi yetkisini büyütememeli.
7. **Tek onaylayıcı var.** Dört göz ilkesi ve "prevent self-review" tek bakımcıyla uygulanamaz. Onay telefondan da verilebilir. Sihirbaz acil durum yedeğidir.
8. **Platform deposu public'tir.** Sektörde altyapı deposu çoğunlukla özeldir. Free planda onay kapısı yalnız public depoda olduğu için bu depo public'tir. Sır, IP, kişisel veri ve hukuki gerekçe depoya girmez; CI tarar.
9. **Keycloak realm'i Terraform Keycloak sağlayıcısıyla ya da keycloak-config-cli ile değil, var olan uzlaştırıcılarla yönetilir.** O uzlaştırıcılarda kuru koşu ve izin listesi zaten vardır; sözleşme (plan, onay, uygula, boş plan) aynıdır.
10. **Değişmeyen eski sapma:** canary yoktur (ADR-0089 sapma 2). Göçün uygulama açılışında koşması ve imaj kanıtının doğrulanmaması bu ADR'yle kapanır (karar 6); ürünler geçene dek geçiş sapmasıdır.

## Considered Options

- **Bugünkü model (Mac'ten sihirbaz):** çalışıyor ama yayın başına kopya betik, tek kişi, ayarlar kodda değil. Reddedildi.
- **Sunucuda self-hosted runner, dağıtım Actions'tan:** public depolarda güvensiz; özel depoda Free planda onay kapısı yok. Reddedildi.
- **GitHub planını yükseltmek:** özel depoda zorunlu onaylayıcı Team planında da yok, yalnız Enterprise'da. Gerek yok.
- **Her ürün deposunda ayrı onaylı yayın iş akışı (App olmadan, GITHUB_TOKEN ile):** toplu yayın her ürün için ayrı onay ister; ürünler arası sıra ve bağımlılık tek yerde denetlenemez. Tek tren seçildi; bedeli trenin App anahtarıdır.
- **Dokploy uygulamalarını Git'ten compose'a taşımak:** Dokploy compose dosyasını Git'ten okuyabilir. Ama bütün uygulamaların taşınması büyük ve riskli bir geçiştir; plan, drift ve onay yine ayrı yapılmak zorundadır. Reddedildi.
- **OpenTofu yerine yalnız kendi YAML uzlaştırıcımız:** daha az bağımlılık, ama sektörün plan/state/içe aktarma araçlarını yeniden yazmak olur. Yalnız Dokploy sağlayıcısı yetmezse yedek yoldur.
- **Pulumi (topluluk Dokploy sağlayıcısı var):** genel amaçlı dil avantajı var, ama OpenBao seçimindeki ölçütle (en yaygın açık kaynak) OpenTofu ve HCL önde.
- **Ajanın hatayı kendiliğinden düzeltmesi (self-heal):** elle yapılan acil bir değişikliği sessizce geri alabilir; önce raporla başlanır.

## Kaynaklar

- GitHub, ortamlar ve koruma kuralları (Free planda zorunlu onaylayıcı yalnız public depoda): <https://docs.github.com/en/actions/reference/workflows-and-actions/deployments-and-environments>
- GitHub, dağıtım onayı: <https://docs.github.com/en/actions/how-tos/deploy/configure-and-manage-deployments/review-deployments>
- GitHub REST, bir koşunun onay geçmişi: <https://docs.github.com/en/rest/actions/workflow-runs#get-the-review-history-for-a-workflow-run>
- GitHub REST, Deployments (dışarıdaki dağıtıcı ve durum kaydı): <https://docs.github.com/en/rest/deployments/deployments>
- GitHub, güvenli kullanım (self-hosted runner ve public depo): <https://docs.github.com/en/actions/reference/security/secure-use>
- GitHub, iş akışından iş akışı tetiklemek (GITHUB_TOKEN ve App token'ı): <https://docs.github.com/en/actions/how-tos/write-workflows/choose-when-workflows-run/trigger-a-workflow>
- GitHub, App kurulum token'ı (bir saat): <https://docs.github.com/en/apps/creating-github-apps/authenticating-with-a-github-app/generating-an-installation-access-token-for-a-github-app>
- GitHub, OpenID Connect: <https://docs.github.com/en/actions/concepts/security/openid-connect>
- GitHub, artifact attestations: <https://docs.github.com/en/actions/how-tos/secure-your-work/use-artifact-attestations/use-artifact-attestations>
- OpenGitOps ilkeleri: <https://opengitops.dev/> · Argo CD: <https://argo-cd.readthedocs.io/en/stable/> · Flux: <https://fluxcd.io/flux/concepts/>
- OpenTofu, state ve plan şifreleme (OpenBao anahtar sağlayıcısı): <https://opentofu.org/docs/language/state/encryption/> · plan: <https://opentofu.org/docs/cli/commands/plan/> · `lifecycle`: <https://opentofu.org/docs/language/meta-arguments/lifecycle/>
- Cloudflare Terraform sağlayıcısı: <https://registry.terraform.io/providers/cloudflare/cloudflare/latest>
- Dokploy API: <https://docs.dokploy.com/docs/api> · Dokploy CLI: <https://github.com/Dokploy/cli> · topluluk Terraform sağlayıcısı: <https://github.com/ahmedali6/terraform-provider-dokploy>
- Ansible, `ansible-pull`: <https://docs.ansible.com/ansible/latest/cli/ansible-pull.html>
- OpenBao AppRole: <https://openbao.org/docs/auth/approle/>
- Continuous Delivery: <https://continuousdelivery.com/>
- Google SRE, release engineering: <https://sre.google/sre-book/release-engineering/> · toil: <https://sre.google/sre-book/eliminating-toil/>
- DORA dört ölçüt: <https://dora.dev/guides/dora-metrics-four-keys/>
- Genişletme–daraltma (parallel change): <https://martinfowler.com/bliki/ParallelChange.html> · Postgres göç lint'i (squawk): <https://squawkhq.com/>

## Ek (2026-12-08): "yayın treni"nin adı "toplu yayın" oldu

Karar (Yusuf, 2026-12-08): "tren" adı Türkçede kötü duruyor. Bir ya da birkaç ürünü tek onayla production'a çıkaran iş akışına (İngilizcesi release train) bundan sonra **toplu yayın** denir. Bu ADR'deki kararların hiçbiri değişmez; yalnız ad değişir.

- Bu ADR'nin metninde geçen "yayın treni" ve "tren" "toplu yayın", "Keycloak treni" "Keycloak toplu yayını", "geri alma treni" "geri alma yayını" diye okunur. Kabul edilmiş ADR yeniden yazılmadığı için metin olduğu gibi kaldı.
- Kodda kısa biçim `toplu`: `skylab-infra`'daki Go paketleri `toplu/prsatir`, `toplu/etiket`, `toplu/ghpr`; deneme iş akışının günlük satırı `TOPLU YAYIN İTİŞİ: GEÇTİ`.
- Hat adımlarının kısa kimlikleri (`TR-1`, `TR-2` …) aynı kalır. Ortam, GitHub App, sır ve değişken adlarında "tren" yoktu; onlar da değişmez.
- Bugün Mac'ten tek komutla koşan `toplu-*` yayın sihirbazları aynı işi yapar ve hat geldikten sonra da yedek yol olarak kalır ([ADR-0089](0089-main-goes-to-sandbox-production-promotes-the-same-tree-from-a-squashed-branch.md)); ad bu yüzden ortaktır.
