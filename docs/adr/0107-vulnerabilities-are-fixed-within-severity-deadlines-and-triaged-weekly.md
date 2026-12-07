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

   - Medium ve low süreleri kararda yoktu; sektörle uyum kuralıyla FedRAMP'ın değerleri alındı.
   - Önem kaynağın verdiği derecedir: Dependabot'ta GitHub Advisory'nin önemi, CodeQL'de `security_severity_level`, Trivy'de bulgunun önemi. Kaynak önemi bilmiyorsa bulgu medium sayılır ve triyajda derecelenir.
   - Süre uyarının açıldığı anda başlar. Düzeltilmiş sürüm henüz yoksa süre düzeltmenin yayımlandığı gün yeniden başlar. Arada triyaj bir telafi önlemi yazar (etkilenen özelliği kapatmak, girdiyi kenarda süzmek gibi) ya da bulgunun platformda erişilemediğini kanıtıyla gösterir.
   - **Giderildi, production'da düzeltilmiş sürüm koşuyor demektir.** Dependabot uyarısı main düzelince kendiliğinden kapanır. Triyaj, ürünün production'da koşan sürümünün düzeltmeyi içerdiğine bakar; içermiyorsa bulgu açık sayılır. Yayınlar ADR-0105'in hattıyla gider; açık gideren yayın başka bir işi beklemez.
   - Sunucu işletim sistemi paketleri aylık bakım penceresinde yamanır. KEV'deki ya da critical bir sunucu açığı pencereyi beklemez.

2. **Kapsam.** Platform ürünlerinin depoları (kuruluşun güvenlik yapılandırmasının bağlandığı depolar) ve onların production'da koşan imajları. Deposu başka bir ekibin olan üründe (ör. mobil uygulama) düzeltmeyi deposunun sahibi yapar; süre aynıdır, triyaj sahibine not hazırlar ve özette gösterir.

3. **Toplayıcı: günlük zamanlanmış iş akışı.**
   - Kuruluşun özel (private) operasyon deposunda koşar. Bulgular giderilmeden herkese açık bir depoda durmaz.
   - Her gün 06:00'da (İstanbul) koşar. Pazartesi koşusu haftanın kaydını açar.
   - Kimliği salt okur bir GitHub App'tir. İzinleri yalnız Dependabot uyarıları, code scanning uyarıları ve secret scanning uyarıları okuma ile depo üst verisidir; ürün depolarına kurulur. Kısa ömürlü kurulum token'ı her koşuda yeniden alınır (`actions/create-github-app-token`, SHA'ya sabitli).
   - Her depo için açık uyarıları REST API'den okur: Dependabot uyarıları, code scanning uyarıları (CodeQL ve Trivy), secret scanning uyarıları. Secret scanning bulguları bu ADR'nin sürelerine değil sızıntı müdahale yordamına girer; özette yalnız sayılır.
   - CISA KEV kataloğunun JSON beslemesini indirir ve CVE kimliklerini eşler. FIRST'ün EPSS puanını bilgi olarak ekler; süreyi EPSS değiştirmez.
   - Her bulgu için depo, kaynak, önem, KEV olup olmadığı, ilk görülme, düzeltilmiş sürüm, son gün ve gecikme hesaplanır.
   - Sonucu iki yere yazar: makinece okunur JSON yapıtı (90 gün saklanır) ve özel depoda haftanın tek kaydı (issue, "Açık triyajı YYYY-Www"). Günlük koşu aynı kaydın gövdesini günceller; bu güncelleme e-posta göndermez.
   - **Hemen bildirim:** günlük koşu yeni bir KEV eşleşmesi ya da yeni bir critical bulgu görürse kayda Yusuf'u anan bir yorum yazar. GitHub bunu e-postayla iletir. Haftalık tek e-postanın tek istisnası budur. Bu bulgunun triyajı aynı gün yapılır, pazartesiyi beklemez.

4. **Haftalık triyaj: ajan rutini, Yusuf'a tek özet.**
   - Pazartesi toplayıcıdan sonra triyaj ajanı haftanın kaydını ve JSON yapıtını okur. Her açık bulgu için sırasıyla şunlara bakar:
     - **Düzeltme PR'ı.** Dependabot'un PR'ı varsa ve denetimleri yeşilse deponun kurallarıyla birleştirilir. Yoksa ajan düzeltme PR'ı açar (sürüm yükseltme, kod düzeltmesi).
     - **Yayın.** main'e girmiş ama production'a çıkmamış düzeltme, sürenin dolmasından önce yayına alınır.
     - **Yanlış pozitif.** Bulgu yanlışsa ya da kod platformda erişilmiyorsa uyarı GitHub'da kapatılır (dismiss). Kapatma yorumu kanıtı yazar.
     - **Düzeltme yoksa** telafi önlemi önerilir.
   - Ajan sonunda kaydın gövdesine "Triyaj" bölümünü yazar ve kaydı Yusuf'a atar. Atama haftanın tek e-postasıdır. Özette şunlar bulunur:
     - önem başına açık sayısı ve geçen haftaya göre değişim;
     - süresi geçenler ve bu hafta dolacaklar;
     - ajanın birleştirdiği, açtığı ve kapattığı (gerekçesiyle);
     - Yusuf'un kararını bekleyenler (risk kabulü, sahibi başka olan depolar);
     - ölçüler: önem başına süresinde giderilenlerin oranı ve ortalama giderme süresi.
   - **Yedek:** salı 12:00'de kayıtta "Triyaj" bölümü yoksa iş akışı kaydı ham özetle Yusuf'a atar ("triyaj yapılmadı"). Ajan koşmasa da özet gelir.

5. **Risk kabulü yalnız Yusuf'undur.**
   - Süresi içinde giderilemeyen bulgu için kabulü Yusuf verir. Uyarı GitHub'da "tolerable risk" ya da "won't fix" ile kapatılır; yorum gerekçeyi ve en geç 90 günlük bitiş tarihini yazar.
   - Bitiş tarihi geçen kabul triyajda yeniden açılır.
   - Ajan risk kabul edemez; yalnız yanlış pozitif ve erişilemeyen kod gerekçesiyle kapatır, her kapatmayı özette gösterir.

## Consequences

- Özel operasyon deposuna toplayıcı iş akışı ve betiği girer. GitHub App'i kuruluş sahibi oluşturur ve ürün depolarına kurar. Özel anahtarı o deponun Actions sırrıdır.
- Kuruluş güvenlik yapılandırmasının açılması (bağımlılık grafiği, Dependabot uyarıları ve güvenlik güncellemeleri, CodeQL) toplayıcının ön şartıdır. Açılınca birikmiş uyarılar ilk triyajlarda bu sürelerle işlenir. Birikmiş uyarıların süresi kararın tarihinden (2026-12-07) başlar.
- ADR-0103'ün imaj taraması eki değişmez: Trivy SARIF'i code scanning'e yüklemeye devam eder; toplayıcı onu oradan okur.
- ADR-0105'in hattı açık gideren yayınları da taşır; giderme süresi yayın sırasında öncelik sebebidir.

## Endüstri uygulamasıyla karşılaştırma

Karşılaştırılan: CISA BOD 22-01 (KEV), FedRAMP sürekli izleme, PCI DSS 4.0.1 madde 6.3.3, GitHub'ın güvenlik uyarıları, FIRST CVSS ve EPSS.

**Uyanlar:**
- KEV kataloğu ayrı ve en öncelikli sınıftır (CISA BOD 22-01). Bizim hedefimiz (48 saat) BOD 22-01'in iki haftasından sıkıdır.
- Critical 7 gün ve high 30 gün, PCI DSS'in kritik ve yüksek yamalar için bir aylık sınırını ve FedRAMP'ın high bulgular için 30 gününü karşılar. Medium 90 ve low 180 gün FedRAMP'ın değerleridir.
- Önem CVSS bantlarıyla verilir (FIRST CVSS). EPSS süreyi değiştirmez, önceliklendirmeye yardım eder.
- Süre bulgunun açılmasıyla başlar; giderildi, production'da koşan sürüme göre ölçülür; risk kabulü adı belli bir sahibin, süreli kararıdır (FedRAMP'ın sapma isteği gibi).
- Kaynaklar GitHub'ın kendi uyarılarıdır (Dependabot, CodeQL, code scanning'e yüklenen Trivy SARIF'i); ek bir tarama servisi kurulmaz.
- Ölçü olarak süresinde giderilme oranı ve ortalama giderme süresi (MTTR) izlenir.

**Sapmalar:**
1. **İmaj taraması yayını kırmaz** (ADR-0103 imaj taraması eki, sapma 1). Sektörde düzeltmesi yayımlanmış critical bulguda hat durur. Bugün imajlardaki bulgu tabanı bilinmiyor. Bu ADR'nin süreleri tarama sonucunu yayın kapısı yerine sürelerle izler. Kapanış ADR-0103'teki gibi: ilk taramalar temizlenince kırma eşiği açılır.
2. **İmajlarda medium ve low görünmez.** Trivy yalnız high ve critical raporlar (ADR-0103 imaj taraması eki, sapma 2). Medium ve low süreleri imaj bulgularında uygulanamaz, yalnız Dependabot ve CodeQL bulgularında uygulanır. Kapanış: ADR-0103'ün sapması kapanınca.
3. **Sunucu işletim sistemi paketleri taranmıyor.** Paketler aylık bakım penceresinde yamanır, ama açık bulan bir tarama yok; sunucu açığı ancak duyuru okunarak fark edilir. Kapanış: ADR-0105'in sunucudaki yayın ajanı paketlerin güvenlik güncellemelerini haftalık okuyup toplayıcının yapıtına yazar.
4. **Haftalık triyaj.** Sektörde triyaj sürekli ya da günlüktür. Bizde toplama ve KEV/critical bildirimi günlüktür; insan kararı gerektiren triyaj haftalıktır. 7 günlük critical süresi haftalık aralıkla tutmayacağı için KEV ve critical bulgunun triyajı bildirildiği gün yapılır (karar 3).

## Considered Options

- **Yalnız ajan rutini, iş akışı yok:** ajanın koştuğu makine kapalıysa hiçbir şey toplanmaz; KEV'in günlük denetimi kaçar.
- **GitHub'ın uyarı e-postaları:** her uyarı ayrı e-posta olur; süre, KEV eşlemesi ve gecikme yoktur.
- **İş akışını herkese açık e-skylab'da koşmak:** giderilmemiş açıkların listesi herkese açık olur.
- **Ayrı bir açık yönetimi servisi (OWASP Dependency-Track, ticari SCA):** bakımı ve barındırması gereken bir servis daha; GitHub'ın uyarıları aynı veriyi veriyor.
- **Kişisel erişim token'ı (PAT) ile okumak:** bir kişiye bağlı ve uzun ömürlüdür; GitHub App'in token'ı kısa ömürlü ve yalnız okuma izinlidir.

## Kaynaklar

- CISA, BOD 22-01 Reducing the Significant Risk of Known Exploited Vulnerabilities: https://www.cisa.gov/news-events/directives/bod-22-01-reducing-significant-risk-known-exploited-vulnerabilities
- CISA, Known Exploited Vulnerabilities Catalog: https://www.cisa.gov/known-exploited-vulnerabilities-catalog
- FedRAMP, Continuous Monitoring Strategy Guide (high 30, moderate 90, low 180 gün): https://www.fedramp.gov/
- PCI Security Standards Council, PCI DSS v4.0.1: https://www.pcisecuritystandards.org/document_library/
- FIRST, CVSS v3.1 Specification (önem bantları): https://www.first.org/cvss/v3.1/specification-document
- FIRST, EPSS: https://www.first.org/epss/
- GitHub, REST API: Dependabot alerts: https://docs.github.com/en/rest/dependabot/alerts
- GitHub, REST API: Code scanning alerts: https://docs.github.com/en/rest/code-scanning/code-scanning
- GitHub, REST API: Secret scanning alerts: https://docs.github.com/en/rest/secret-scanning/secret-scanning
- GitHub, Authenticating with a GitHub App in a GitHub Actions workflow: https://docs.github.com/en/apps/creating-github-apps/authenticating-with-a-github-app/making-authenticated-api-requests-with-a-github-app-in-a-github-actions-workflow
- ADR-0103 (sürüm, imaj taraması eki), ADR-0105 (yayın hattı ve yayın ajanı).
