---
status: accepted
---

# Açıklar önem derecesine göre süresi içinde giderilir: CISA KEV kataloğundaki açık hemen, critical 7 günde, high 30 günde; bulguları her gün bir iş akışı toplar, her hafta bir triyaj tek özetle sonuçlanır

Platform depolarında açık bulan üç kaynak var: Dependabot uyarıları (bağımlılıklar), CodeQL (kod) ve Trivy (yayımlanmış imajlar; ADR-0103'ün 2026-12-04 imaj taraması eki). Sonuçları GitHub'da depo depo duruyor. Bir açığın ne kadar sürede giderileceğini söyleyen kural, bulguları düzenli toplayan ve sahibine bildiren bir iş yok. Bir uyarı açıldığında onu ancak depoyu açan biri görüyor; süre ve öncelik yok.

Sektör uyum denetimi (2026-12, G20) bunu sapma saydı. Karar (Yusuf, 2026-12-07): açık giderme süreleri critical 7 gün, high 30 gün; CISA'nın bilinen istismar edilmiş açıklar kataloğundakiler (KEV) hemen; triyaj haftalık, triyajı bir ajan yapar, Yusuf'a özet gider.

## Karar

1. **Giderme süreleri.**

   | Sınıf | Süre |
   | --- | --- |
   | CISA KEV kataloğunda (önemi ne olursa olsun) | hemen: bulunduğu gün başlanır, hedef 48 saat |
   | critical (CVSS 9.0–10.0) | 7 gün |
   | high (CVSS 7.0–8.9) | 30 gün |
   | medium (CVSS 4.0–6.9) | 90 gün |
   | low (CVSS 0.1–3.9) | 180 gün |

   - Kararda olmayan, sektörle uyum kuralıyla eklenenler: KEV için 48 saatlik hedef ("hemen"in ölçüsü), medium ve low süreleri (FedRAMP'ın değerleri) ve risk kabulünün en çok 90 günlük süresi (karar 5).
   - Önem kaynağın verdiği derecedir: Dependabot'ta GitHub Advisory'nin önemi, CodeQL'de `security_severity_level`, Trivy'de bulgunun önemi. Kaynak önemi bilmiyorsa bulgu medium sayılır ve triyajda derecelenir.
   - **Süre ne zaman başlar.** Uyarının açıldığı an (`created_at`). Bu kararın tarihinden önce açılmış ya da kuruluşun güvenlik yapılandırması açılınca birikmiş uyarılarda başlangıç `max(created_at, 2026-12-07)`'dir. Düzeltilmiş sürüm yoksa süre, toplayıcının düzeltilmiş sürümü ilk gördüğü gün yeniden başlar. Arada triyaj bir telafi önlemi yazar (etkilenen özelliği kapatmak, girdiyi kenarda süzmek gibi) ya da bulgunun platformda erişilmediğini kanıtıyla gösterir.
   - **Giderildi, production'da düzeltilmiş sürüm koşuyor demektir.** main'de düzelmek yetmez. Ölçüsü karar 3'te.
   - Sunucu işletim sistemi paketleri aylık bakım penceresinde yamanır. KEV'deki ya da critical bir sunucu açığı pencereyi beklemez.

2. **Kapsam.**
   - Toplayıcının GitHub App'inin kurulu olduğu ürün depoları ve onların production'da koşan imajları. Kuruluşun güvenlik yapılandırmasının bağlandığı platform depolarının hepsine kurulur.
   - Deposu başka bir ekibin olan ürün (Forms, mobil uygulama) App kurulursa aynı sürelerle izlenir; düzeltmeyi deposunun sahibi yapar, triyaj ona not hazırlar. App kurulu değilse ürün kapsam dışıdır ve haftalık özet onu "izlenmiyor" diye yazar.

3. **Toplayıcı: günlük zamanlanmış iş akışı.**
   - Kuruluşun özel (private) operasyon deposunda koşar. Giderilmemiş açıkların listesi herkese açık bir depoda durmaz.
   - Her gün 06:17'de (İstanbul; cron `17 3 * * *` UTC) koşar. Tam saatte GitHub zamanlaması gecikebildiği için dakika kaydırılmıştır. Pazartesi koşusu haftanın kaydını açar.
   - Kimliği salt okur bir GitHub App'tir. İzinleri Dependabot uyarıları, code scanning uyarıları ve secret scanning uyarıları okuma ile depo üst verisidir. Kısa ömürlü kurulum token'ı her koşuda yeniden alınır (`actions/create-github-app-token`, SHA'ya sabitli). Özel anahtarı operasyon deposunun Actions sırrıdır.
   - Her depo için uyarıları REST API'den okur: açık olanların yanında düzeltilmiş ve kapatılmış olanları da (ölçü ve süresi dolan risk kabulleri için). Kaynaklar Dependabot, code scanning (CodeQL ve Trivy) ve secret scanning'dir. Secret scanning bulguları bu ADR'nin süreleriyle değil, sızan sırrı döndürerek ele alınır; özette yalnız sayılır.
   - CISA KEV kataloğunun JSON beslemesini indirir ve CVE kimliklerini eşler. FIRST'ün EPSS puanını bilgi olarak ekler; süreyi EPSS değiştirmez.
   - Her bulgu için depo, kaynak, önem, KEV olup olmadığı, süre başlangıcı, düzeltilmiş sürüm, son gün ve gecikme hesaplanır.
   - **Production'da giderildi ölçüsü:**
     - İmaj bulgusu: uyarının production etiketinin code scanning kategorisindeki (`trivy-<imaj>-production`) örneği kapandıysa giderilmiştir. Kategorinin durumu uyarının kendi durumundan değil, uyarı örnekleri (alert instances) ucundan okunur; uyarı bütün kategorilerde kapanınca kapalı görünür.
     - Bağımlılık ve kod bulgusu: uyarının kapandığı anda main'in ucundaki commit, production'da koşan imajın kaynak commit'inin main'deki atasıysa (`git merge-base --is-ancestor`) giderilmiştir. Kaynak commit imajın `org.opencontainers.image.revision` etiketidir; etiketi basmayan imajda `sha-<7>` etiketinden ya da imaj kanıtındaki (attestation) kaynak commit'ten okunur. İmaj main'de bir kez derlenip terfi ettiği için (ADR-0103) bu bir main commit'idir. Hotfix imajında kilit dosyasına içerikle bakılır.
     - Giderme anı: ADR-0105'in Deployment kaydının zamanı. Hat kurulana dek sürümün GitHub Release zamanı (ADR-0103).
   - **Yazdığı yerler:**
     - Makinece okunur JSON yapıtı, 90 gün saklanır. Ayrıntının hepsi buradadır.
     - Özel depoda haftanın tek kaydı (issue, "Açık triyajı YYYY-Www"). Toplayıcı kaydın gövdesinde yalnız kendi işaretli bloğunu (`<!-- toplayici -->` … `<!-- /toplayici -->`) günceller; triyajın yazdığı bölüme dokunmaz. Gövde GitHub'ın 65.536 karakter sınırına sığsın diye sayılar ve gecikenler gövdededir, tam liste yapıttadır.
   - **Hemen bildirim:** günlük koşu yeni bir KEV eşleşmesi ya da yeni bir critical bulgu görürse kayda `acil` etiketini koyar ve Yusuf'u anan bir yorum yazar. Bu yorum ayrı bir e-postadır.
   - **Yükseltme:** süresinin dolmasına 2 gün kalmış, giderilmemiş ve risk kabulü olmayan bulgu için Yusuf'u anan ikinci bir yorum yazılır, bulgu başına bir kez.

4. **Triyaj: ajan rutini.**
   - Ajan rutini her gün toplayıcıdan sonra koşar.
     - Kayıtta `acil` etiketi varsa o gün yalnız yeni KEV ve critical bulguların triyajını yapar ve etiketi kaldırır.
     - Pazartesi bütün açık bulguların triyajını yapar.
   - Her bulgu için sırasıyla şunlara bakar:
     - **Düzeltme PR'ı.** Dependabot'un PR'ı varsa ve denetimleri yeşilse deponun kurallarıyla birleştirilir. Yoksa ajan düzeltme PR'ı açar (sürüm yükseltme, kod düzeltmesi).
     - **Yayın.** main'e girmiş ama production'a çıkmamış düzeltme için ajan yayın isteğini hazırlar. Production onayı Yusuf'undur (ADR-0105 karar 2); hat kurulana dek bugünkü yayın yolu kullanılır. main'de yayımlanmamış başka iş varsa düzeltme ADR-0103'ün hotfix yoluyla gider.
     - **Yanlış pozitif.** Bulgu yanlışsa ya da kod platformda erişilmiyorsa uyarı GitHub'da kapatılır (dismiss). Kapatma yorumu kısa tutulur (GitHub 280 karakterle sınırlar): gerekçe sınıfı, tarih ve yapıttaki kanıtın bağlantısı.
     - **Düzeltme yoksa** telafi önlemi önerilir.
   - Pazartesi triyajının sonunda ajan kaydın gövdesine "Triyaj" bölümünü yazar ve `triyaj-yapildi` etiketini koyar. Etiket, operasyon deposunda bir iş akışını tetikler (`on: issues: types: [labeled]`); iş akışı `GITHUB_TOKEN` ile kaydı Yusuf'a atar. Atama haftanın özet e-postasıdır. Atamayı ajan yapmaz: ajan bakımcının oturumuyla koşar ve GitHub kişinin kendi işlemi için e-posta göndermez. Özette şunlar bulunur:
     - önem başına açık sayısı ve geçen haftaya göre değişim;
     - süresi geçenler ve bu hafta dolacaklar;
     - ajanın birleştirdiği, açtığı ve kapattığı (gerekçesiyle);
     - Yusuf'un kararını bekleyenler: risk kabulü, yayın onayı, sahibi başka olan depolar;
     - ölçüler: önem başına süresinde giderilenlerin oranı ve ortalama giderme süresi (MTTR).
   - **Yedek:** salı 12:17'de kayıtta `triyaj-yapildi` etiketi yoksa iş akışı kaydı ham özetle Yusuf'a atar ("triyaj yapılmadı"). Ajan koşmasa da özet gelir.
   - **E-posta sayısı.** Haftada bir özet e-postası; ayrıca yalnız `acil` ve yükseltme yorumları. Bunun için operasyon deposu "Participating and @mentions" ile izlenir (kaydın açılması e-posta göndermez). GitHub'ın kendi Dependabot ve code scanning uyarı bildirimleri yalnız GitHub'da gösterilecek biçimde ayarlanır; toplayıcı onların yerini tutar.
   - **Kimlik.** Ajan rutini bugünkü öbür ajan işleri gibi operasyon makinesinde, bakımcının GitHub oturumuyla koşar. Ayrı bir makine kimliği yoktur (sapma 4). Yusuf'a giden bütün bildirimleri (atama, `acil`, yükseltme) iş akışı yazar, ajan yazmaz.

5. **Risk kabulü yalnız Yusuf'undur.**
   - Süresi içinde giderilemeyen bulgu için kabulü Yusuf verir. Uyarı GitHub'da kapatılır (Dependabot'ta `tolerable_risk`, code scanning'de `won't fix`). Kısa yorum bitiş tarihini (en geç 90 gün) ve yapıttaki gerekçenin bağlantısını yazar.
   - Bitiş tarihi geçen kabul triyajda yeniden açılır; iki kaynakta da kapatılmış uyarı yeniden açılabilir.
   - Ajan risk kabul edemez. Yalnız yanlış pozitif ve erişilmeyen kod gerekçesiyle kapatır; her kapatmayı özette gösterir.

## Consequences

- Özel operasyon deposuna toplayıcı iş akışı ve betiği girer. GitHub App'i kuruluş sahibi oluşturur ve ürün depolarına kurar.
- Kuruluşun güvenlik yapılandırmasının açılması (bağımlılık grafiği, Dependabot uyarıları ve güvenlik güncellemeleri, CodeQL) toplayıcının ön şartıdır. Açılınca birikmiş uyarılar ilk triyajlarda bu sürelerle işlenir.
- ADR-0103'ün imaj taraması eki aynen geçerlidir: Trivy SARIF'i code scanning'e yükler, toplayıcı onu oradan okur. Eki zaten varsayılan olarak sabit etiketleri (`production`, `latest`) tarar. Commit'e özgü bir etiketle (`sha-<7>`) tarayan çağrı sabit bir etikete (ör. `main`) ya da varsayılana döner ve eski `sha-<7>` kategorileri silinir: her derleme yeni bir kategori açar, eski kategorideki uyarılar hiç "düzeldi" olmaz ve sayıları şişirir.
- ADR-0105'in hattı açık gideren yayınları da taşır. Giderme süresi yayın sırasında öncelik sebebidir; onay yine Yusuf'undur.

## Endüstri uygulamasıyla karşılaştırma

Karşılaştırılan: CISA BOD 22-01 (KEV), FedRAMP (RA-5(d) süreleri), PCI DSS 4.0.1 madde 6.3.3, NIST SSDF (SP 800-218) RV.1 ve RV.2, GitHub'ın güvenlik uyarıları, FIRST CVSS ve EPSS.

**Uyanlar:**
- KEV kataloğu ayrı ve en öncelikli sınıftır (CISA BOD 22-01). BOD 22-01'de son tarih katalog kaydındadır: 2021 ve sonrası CVE'lerde varsayılan iki hafta, öncekilerde altı ay; CISA kısaltabilir. Bizim 48 saatlik hedefimiz bundan sıkıdır.
- Medium 90 ve low 180 gün FedRAMP'ın RA-5(d) değerleridir. FedRAMP high için 30 gün der; bizim critical 7 gün ve high 30 gün buna eşit ya da sıkıdır. FedRAMP'ın 2026 açık tespit ve müdahale kuralları süreyi etkiye ve internete açıklığa göre daha da kısaltır; bizde KEV sınıfı bunu kısmen karşılar (internete açık ama KEV'de olmayan bulguya kısaltma yoktur).
- PCI DSS 4.0.1 madde 6.3.3 critical açıkların yamasını yayımlandıktan sonra bir ay içinde ister, öbürlerini kuruluşun belirlediği süreye bırakır. Critical 7 ve high 30 günümüz bundan sıkıdır.
- Önem CVSS bantlarıyla verilir (FIRST CVSS). EPSS süreyi değiştirmez, önceliklendirmeye yardım eder.
- Açıklar sürekli toplanır ve riskine göre ele alınır (NIST SSDF RV.1, RV.2): toplama ve KEV/critical triyajı günlük, öbür bulguların triyajı haftalıktır.
- Giderildi, production'da koşan sürüme göre ölçülür. Risk kabulü adı belli bir sahibin süreli kararıdır (FedRAMP'ın sapma isteği gibi).
- Kaynaklar GitHub'ın kendi uyarılarıdır (Dependabot, CodeQL, code scanning'e yüklenen Trivy SARIF'i); ek bir tarama servisi kurulmaz.
- Ölçü olarak süresinde giderilme oranı ve ortalama giderme süresi (MTTR) izlenir.

**Sapmalar:**
1. **İmaj taraması yayını kırmaz** (ADR-0103 imaj taraması eki, sapma 1). Sektörde düzeltmesi yayımlanmış critical bulguda hat durur. Bugün imajlardaki bulgu tabanı bilinmiyor; bu ADR tarama sonucunu yayın kapısı yerine sürelerle izler. Kapanış ADR-0103'teki gibi: ilk taramalar temizlenince kırma eşiği açılır.
2. **İmajlarda medium ve low görünmez.** Trivy yalnız high ve critical raporlar (ADR-0103 imaj taraması eki, sapma 2). Medium ve low süreleri imaj bulgularında uygulanamaz, yalnız Dependabot ve CodeQL bulgularında uygulanır. Kapanış: ADR-0103'ün sapması kapanınca.
3. **Sunucu işletim sistemi paketleri taranmıyor.** Paketler aylık bakım penceresinde yamanır, ama açık bulan bir tarama yok; sunucu açığı ancak duyuru okunarak fark edilir. Kapanış ayrı bir karardır, iki yol var:
   - (a) ADR-0105'e ek: sunucudaki yayın ajanı paketlerin güvenlik güncellemelerini okur ve özel operasyon deposuna yazar. Bugün ajanın izinleri buna yetmez, ve bulgular herkese açık altyapı deposuna yazılamaz.
   - (b) Yalnız güvenlik deposundan otomatik güncelleme (`unattended-upgrades`). Aylık bakım penceresi kararına dokunduğu için Yusuf'a seçenek olarak sunulur.
4. **Triyaj ajanının ayrı bir makine kimliği yok.** Sektörde otomasyon kendi kimliğiyle (GitHub App, bot hesabı) çalışır; kimin neyi kapattığı ayrı görünür. Bizde ajan, öbür ajan işleri gibi bakımcının GitHub oturumuyla koşar; kapatmalar ve PR'lar onun adıyla görünür. Gerekçe: rutin bakımcının denetimindeki makinede koşar, ayrı kimlik bir sır ve bakım yükü daha getirir. Kapanış: rutin insansız bir ortama (bulutta zamanlanmış iş) taşınırsa yazma izinli ayrı bir App kurulur.

## Considered Options

- **Yalnız ajan rutini, iş akışı yok:** ajanın koştuğu makine kapalıysa hiçbir şey toplanmaz; KEV'in günlük denetimi kaçar.
- **GitHub'ın uyarı e-postaları:** her uyarı ayrı e-posta olur; süre, KEV eşlemesi ve gecikme yoktur.
- **İş akışını herkese açık e-skylab'da koşmak:** giderilmemiş açıkların listesi herkese açık olur.
- **Ayrı bir açık yönetimi servisi (OWASP Dependency-Track, ticari SCA):** bakımı ve barındırması gereken bir servis daha; GitHub'ın uyarıları aynı veriyi veriyor.
- **Toplayıcıyı kişisel erişim token'ı (PAT) ile koşmak:** insansız bir iş için bir kişiye bağlı ve uzun ömürlü bir token olurdu; GitHub App'in token'ı kısa ömürlü ve yalnız okuma izinlidir.

## Kaynaklar

- CISA, BOD 22-01 Reducing the Significant Risk of Known Exploited Vulnerabilities: https://www.cisa.gov/news-events/directives/bod-22-01-reducing-significant-risk-known-exploited-vulnerabilities
- CISA, Known Exploited Vulnerabilities Catalog: https://www.cisa.gov/known-exploited-vulnerabilities-catalog
- FedRAMP, RFC-0030 öneri belgesi (Rev5 RA-5(d) parametresi: high 30, moderate 90, low 180 gün): https://www.fedramp.gov/rfcs/0030
- FedRAMP, Vulnerability Detection and Response: https://www.fedramp.gov/docs/rev5/vulnerability-detection-and-response/
- PCI Security Standards Council, PCI DSS v4.0.1: https://blog.pcisecuritystandards.org/just-published-pci-dss-v4-0-1
- NIST SP 800-218, Secure Software Development Framework (RV.1, RV.2): https://csrc.nist.gov/pubs/sp/800/218/final
- FIRST, CVSS v3.1 Specification (önem bantları): https://www.first.org/cvss/v3.1/specification-document
- FIRST, EPSS: https://www.first.org/epss/
- GitHub, REST API: Dependabot alerts: https://docs.github.com/en/rest/dependabot/alerts
- GitHub, REST API: Code scanning alerts: https://docs.github.com/en/rest/code-scanning/code-scanning
- GitHub, REST API: Secret scanning alerts: https://docs.github.com/en/rest/secret-scanning/secret-scanning
- GitHub, Authenticating with a GitHub App in a GitHub Actions workflow: https://docs.github.com/en/apps/creating-github-apps/authenticating-with-a-github-app/making-authenticated-api-requests-with-a-github-app-in-a-github-actions-workflow
- ADR-0103 (sürüm, imaj taraması eki), ADR-0105 (yayın hattı ve yayın ajanı).
