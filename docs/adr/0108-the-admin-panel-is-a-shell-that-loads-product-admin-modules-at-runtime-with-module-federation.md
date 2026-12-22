---
status: accepted
---

# Yönetim paneli bir kabuktur: ürünlerin yalnız yöneticiye dönük ekranları ürünün kendi deposunda modül olarak derlenir ve panele çalışma anında Module Federation 2.0 ile yüklenir; kabuk Next.js App Router'da kalır, modülü yalnız tarayıcıda yükler, React'i ve skylcn-ui'yi modüle kendisi verir

Yönetim paneli (`core-frontend`) bugün core'un ekranlarını taşıyor. Bir ürünün yönetim ekranı ya panele, `core-frontend`'e yazılıyor (küçük ürün ekranları panelde durur, [ADR-0020](0020-minor-uis-in-superadmin.md)) ya da ürün kendi ayrı konsolunu açıyor (SkyNotify `notify.`). İlk yolda panel her ürünle büyüyor ve her ürün ekranı panelin deposundan, panelin yayınıyla çıkıyor. İkinci yolda her konsol girişi, kabuğu, kulüp geçişini ve menüyü ayrı ayrı taşıyor; yönetici bir işi bitirmek için konsoldan konsola geçiyor.

Bankaların ve büyük şirketlerin iç portallarında bunun yerleşik bir yolu var: bir kabuk, ekiplerin ayrı geliştirip ayrı yayımladığı ekranları çalışma anında yükler (Capital One, JPMorgan, Zalando'nun lojistik portalı). Panel de bu kabuk olur. Kenar çubuğunun ürüne ait kısmı ve o ürünün sayfaları core'a yazılmaz, ürünün deposundan gelir. Core yalnız orkestratördür.

Engel: Module Federation'ın Next.js eklentisi (`@module-federation/nextjs-mf`) App Router'ı desteklemiyor ve Next.js desteği bitiyor (module-federation/core#3153, "not planned"). Panel App Router'dadır.

Eklentisiz yol denendi ve çalıştı: Next.js App Router'daki kabuk, derlemesinde Module Federation eklentisi olmadan, ürün deposunda derlenmiş bir modülü çalışma anında yükleyip kenar çubuğunda çizdi; sayfada tek React kopyası vardı. Giriş dosyasının bütünlük özeti denetlendi, özeti tutmayan ya da panelin kendi kökeninden gelmeyen modül yüklenmedi ve modül, içerik güvenlik politikası bağlayıcı kipteyken de çalıştı.

## Karar

1. **Hangi ekran modül olur.** Yalnız yöneticiyi ilgilendiren ekran panele modül olur. Üyeyi ilgilendiren ürün (Forms, SkyMail, belgeler, Hesap merkezi) ayrı uygulama kalır. Bu, "küçük ekran panelde, büyük ürün ayrı uygulama" kuralının ([ADR-0020](0020-minor-uis-in-superadmin.md)) yerine geçen ölçüdür: ölçü ekranın büyüklüğü değil, kullanıcısıdır.

2. **Kabuk ile modülün sınırı.**
   - Kabuk: giriş ve oturum, token'ı sunucuda tutup API çağrılarını ileten BFF ([ADR-0058](0058-admin-panel-keeps-tokens-on-its-server.md)), üst çubuk, kenar çubuğunun iskeleti, kulüp ve konsol geçişi, arama, hata ve yükleme durumları, core'un kendi ekranları.
   - Modül: kenar çubuğunda ürünün bölümü (bağlantıları) ve bu bağlantıların açtığı sayfalar. Sayfalar kabuğun modüle ayırdığı tek yol önekinin altındadır (`/<önek>/…`). Önek kayıtta yazılıdır ve core'un ekranlarıyla çakışmaz.
   - Modül kabuğun iç koduna dokunmaz. İkisi arasındaki tek bağ sürümlü bir sözleşme paketidir: modülün dışa açtığı iki giriş (`./menu`, `./app`), kabuğun modüle verdiği yönlendirme, oturum özeti, BFF çağrısı ve hata bildirimi. Sözleşmenin ana sürümü değişirse kabuk eski ana sürümü bir yayın boyunca birlikte taşır.

3. **Teknoloji.**
   - Kabuk Next.js App Router'da kalır. Modülleri Module Federation 2.0'ın çalışma anı API'siyle (`@module-federation/runtime`, `createInstance`) yükler. Bu kod yalnız tarayıcıda, bir istemci bileşeninde çalışır. Kabuğun derlemesine Module Federation eklentisi girmez.
   - Modül ürünün deposunda ayrı bir derleme hedefidir: Rsbuild ve `@module-federation/rsbuild-plugin`. Derleme giriş dosyası `remoteEntry.js`'i ve parça dosyalarını üretir; yayımlanan sürümün dosyaları değişmez. Kabuk, kayıtta adresi yazan sürümlü `remoteEntry.js`'i doğrudan yükler.

4. **React ve skylcn-ui tek kopyadır.**
   - Kabuk `react`, `react-dom`, `react/jsx-runtime`, skylcn-ui (kullandığı alt yollarıyla) ve sözleşme paketini paylaşılan modül olarak kendisi kaydeder.
   - Modül bunları `import: false` ile hiç paketlemez; ancak kabuğun verdiğini kullanır. Tek kopya böylece modülün derleme çıktısında görülür. Modülün CI'ı paketinde React olmadığını denetler.
   - Paylaşılanların sürümünü kabuk belirler. Modülün CI'ı kabuğun main'deki sürümlerine karşı derler ve dener. Kayıt modülün sözleşme sürümünü taşır; kabuk, sözleşmesinin ana sürümünü taşımadığı modülü yüklemez.

5. **Kayıt ve sürüm.**
   - Hangi modülün hangi sürümünün yükleneceği kayıttadır: ad, SemVer sürümü (ürünler SemVer ile yayımlanır, [ADR-0103](0103-products-are-versioned-with-semver-and-a-release-tags-the-image-built-once-on-main.md)), giriş dosyasının adresi, bütünlük özeti, sözleşmenin ana sürümü, yol öneki ve görünürlük kuralı.
   - Kayıt ortam başına yapılandırmadır ve öbür production ayarları gibi depoda kod olarak durur ([ADR-0105](0105-production-changes-go-through-an-approved-github-pipeline-and-a-pull-agent-applies-them-on-the-server.md)). Core kaydı okur ve kişiye görebileceği modülleri verir (karar 8). Modül yayını kabuğu yeniden derlemez.
   - Terfi ve geri alma, kayıttaki sürüm satırının değişmesidir ve production'a giden her değişiklik gibi onaylı yayın hattından geçer ([ADR-0105](0105-production-changes-go-through-an-approved-github-pipeline-and-a-pull-agent-applies-them-on-the-server.md)). Bütünlük özeti CI'ın derleme çıktısından gelir, elle yazılmaz.

6. **Barındırma.** Modülün dosyaları ürün deposunun CI'ında main'de bir kez derlenir ve öbür ürün imajları gibi, nerede derlendiğini gösteren imaj kanıtıyla birlikte statik bir imaj olarak yayımlanır ([ADR-0103](0103-products-are-versioned-with-semver-and-a-release-tags-the-image-built-once-on-main.md) ve imaj kanıtı eki). Panelin kendi adresinde, sürümlü ve değişmez bir yolda sunulur: `/_mf/<modül>/<sürüm>/`. Dosyalar uzun süre önbelleğe alınabilir; yeni sürüm yeni yoldur.

7. **Güvenlik.**
   - Kabuk yalnız kendi kökeninden ve `/_mf/` altından modül yükler. Çalışma anı eklentisi kayıttan gelen adresi denetler; başka adres yüklenmez.
   - Kayıt giriş dosyasının SHA-384 özetini taşır. Kabuk betiği `integrity` özniteliğiyle ekler. Modülün parça dosyalarının özetleri derlemede giriş dosyasına yazılır (Rspack `SubresourceIntegrityPlugin`). Bozulmuş ya da değiştirilmiş dosya çalışmaz.
   - İçerik güvenlik politikası aynı kalır (istek başına nonce ve `strict-dynamic`). Politikaya yeni köken eklenmez.
   - Modül token görmez. Kendi ürününün API'sini panelin BFF'sinden çağırır (`/api/bff/<ürün>/…`). BFF o ürün için bilinen yolları ve o ürüne kesilmiş token'ı ekler (her API yalnız kendisine kesilmiş token'ı görür, [ADR-0058](0058-admin-panel-keeps-tokens-on-its-server.md)).
   - Çalışma anında yalnız kulübün kendi depolarında derlenmiş modül yüklenir. Başkasının yazdığı bir eklenti gerekirse çalışma anında yüklenmez, ayrı kökende `sandbox`'lı bir çerçevede çalışır.

8. **Görünürlük core'un yetkisiyle.** Kişinin hangi konsolları açabileceğini bugün core söylüyor (`GET /v1/users/me/shell`). Modüller aynı cevaba girer: core kayıttaki her modülün görünürlük kuralını kişinin yetkisiyle eşler ve yalnız görebileceği modülleri verir. Görünmeyen modülün dosyası tarayıcıya hiç inmez. Görünürlük kolaylıktır, koruma değildir: her işlemi ürünün API'si token'la denetler. Modül kendi düğmelerini ürün API'sinin yetki cevabıyla gösterir.

9. **Hata yalıtımı.** Her modül kendi hata sınırının (error boundary) ve yükleme durumunun içinde çizilir. Modülün dosyası gelmezse, zaman aşımına uğrarsa ya da modül çökerse kabuk ve öbür modüller çalışmaya devam eder. Kenar çubuğunda ürünün başlığı ve "yüklenemedi, yeniden dene" görünür. Hata panelin hata kaydına modülün adı ve sürümüyle gider.

10. **Sunucu tarafı çizim yok.** Modüller yalnız tarayıcıda çizilir. Kabuğun sunucu tarafı (giriş, oturum, BFF, core ekranları) değişmez. Yönetim ekranları arama motoruna açık değildir; modül yüklenirken kabuk iskelet gösterir.

11. **Yerel geliştirme.** Ürünün deposunda `rsbuild dev` modülü yerel bir adresten sıcak yenilemeyle sunar. Panelin `next dev`'i yalnız geliştirmede kayıt satırını bu adresle değiştirir; bu dal imaja girmez (panelin bugünkü `/sandbox-api` deseni gibi). Modül kendi deposunda sözleşme paketinin test kabuğuyla panelsiz de çalışır ve denenir.

12. **İlk modül SkyNotify yönetimidir.** SkyNotify'ın ayrı konsolu (`notify.`) çalışmaya devam eder; `notify.`'nin ileride panele yönlenip yönlenmeyeceği ayrı bir karardır.

## Consequences

- `core-frontend`: modül yükleyici (istemci bileşeni ve çalışma anı eklentileri), kenar çubuğunda modül bölümleri, `/<önek>/[...yol]` sayfası, BFF'ye ürün başına yol listesi ve token, sözleşme paketinin kabuk tarafı.
- core: `GET /v1/users/me/shell` cevabına modüller; ortam başına modül kaydını okumak.
- Ürün depoları (ilk SkyNotify): Rsbuild modül hedefi, sözleşme paketinin modül tarafı, statik imaj, CI'da "pakette React yok" ve bütünlük özeti.
- Keycloak: panel istemcisinin token'ı modülü olan ürünün API'sine kesilebilecek biçimde genişler (BFF oturumun token'ını her API için ayrı token'a çevirir, [ADR-0058](0058-admin-panel-keeps-tokens-on-its-server.md)); `e-skylab-keycloak` uzlaştırıcısında.
- Sözleşme paketi ve kabuğun ortak parçaları web ürünlerinin ortak tasarım sistemi skylcn-ui'yi kullanır ([ADR-0055](0055-skylcn-ui-is-the-shared-design-system.md)); kenar çubuğunun ve sayfa iskeletinin görünümünü modül değil kabuk belirler.
- "Küçük ekran panelde" kuralının yerine karar 1 geçer; aynı ADR'nin kısa link ve `skyl.app` kararları geçerli kalır ([ADR-0020](0020-minor-uis-in-superadmin.md)).
- Panel ilk modülle birlikte bir yükleme bedeli öder: modülün giriş dosyası ve kendi parçaları. React ve skylcn-ui yeniden inmez.

## Endüstri uygulamasıyla karşılaştırma

Karşılaştırılan: Capital One'ın çağrı merkezi uygulaması, JPMorgan'ın iç portalı, Zalando'nun lojistik portalı, American Express One App, Microsoft Azure Portal, Shopify, Stripe ve Atlassian'ın eklenti modelleri, Next.js Multi-Zones.

**Uyanlar:**
- Kabuk ekiplerin ayrı yayımladığı ekranları çalışma anında yükler (Capital One, JPMorgan, Zalando portalı, Amex).
- Kabuk bir manifest ya da yapılandırmadan hangi uygulamanın nereye yükleneceğini okur; uygulamanın menü satırı ve yetkisi bu kayıttadır (Zalando portalının `manifest.json`'u, Capital One'ın JSON ayarı, JPMorgan'ın manifesti).
- React tek sürüme sabitlenir ve tek kopya paylaşılır (JPMorgan, Zalando).
- Giriş ve yetki kabukta ve merkezi bir arka uç vekilindedir; uzak uygulama token taşımaz (Zalando portalının vekili, IETF "OAuth 2.0 for Browser-Based Apps" BFF deseni).
- Başkasının kodu çalışma anında aynı sayfaya alınmaz, sandbox'lı çerçevede çalışır (Shopify, Stripe, Atlassian Forge, Azure Portal).
- Sürümlü, değişmez dosya yolları ve alt kaynak bütünlüğü (W3C Subresource Integrity); yapıt kanıtı (SLSA, GitHub artifact attestations).
- Her mikro ön yüz kendi hata sınırında çizilir; biri çökünce öbürleri çalışır.

**Sapmalar:**
1. **Kabukta Module Federation derleme eklentisi yoktur;** yalnız çalışma anı API'si vardır. Zalando'nun kabuğu webpack eklentisiyle derlenir. Bedeli: kabuk paylaşılanı yalnız verir, modülden paylaşılan alamaz; modülü `import` sözdizimiyle değil `loadRemote` ile yükler; modülün tipleri Module Federation'ın tip üretiminden değil sözleşme paketinden gelir. Gerekçe: Next.js eklentisi App Router'ı desteklemiyor; kabuğu başka çatıya taşımak panelin oturum, BFF ve test katmanını baştan yazmak demek (Considered Options).
2. **Kabuğun React'ini Next.js belirler.** App Router Next.js'in kendi içinde taşıdığı React'i kullanır; modüller bu kopyayı alır. Bu kopya canary sürüm adı taşıdığı için modül React'e sürüm aralığı koşulu koymaz (`requiredVersion: false`). React'in sürümü Next.js'in sürümüyle birlikte yükselir; modüllerin CI'ı bu yüzden kabuğun main'ine karşı derler.
3. **Modüller sunucu tarafında çizilmez.** Amex One App ve Modern.js'in Module Federation'ı modülü sunucuda da çizer. Yönetim ekranları arama motoruna açık olmadığı ve kabuk sunucuda çizildiği için bu bedel ilk açılıştaki iskelettir.
4. **Kabuğu ayrı bir platform ekibi yönetmez.** Capital One, JPMorgan ve Zalando'da kabuğun bir ekibi var. Bizde kabuğu ve modülleri aynı küçük ekip yazar; kabuk bu yüzden küçük tutulur ve sözleşme dar ve sürümlüdür.

## Considered Options

- **Kabuğu Modern.js'e ya da Rsbuild'e taşımak:** Module Federation ekibinin Next.js yerine önerdiği yol; Modern.js modülü sunucuda da çizer. Ama panelin 96 sayfası, oturumu, BFF rotaları, içerik güvenlik politikası ve testleri Next.js'e yazılı; taşıma bunların hepsini yeniden yazmak ve BFF'nin güvenlik incelemesini baştan yapmak demek. Rsbuild tek başına sunucusuz bir SPA üretir; BFF ayrı bir sunucuya taşınmak zorunda kalır. Modüller zaten tarayıcıda çizilebildiği için sunucu tarafı çizimin kazancı bu bedeli karşılamıyor.
- **`@module-federation/nextjs-mf`:** App Router'ı desteklemiyor, Next.js desteği bitiyor.
- **Vinext (Next.js'i Vite üzerinde çalıştırmak) ve `@module-federation/vite`:** App Router ile sunucu tarafı çizimi destekliyor, ama Vinext kendi belgesinde her production yükü için hazır olmadığını söylüyor. Olgunlaşınca yeniden bakılır; sözleşme paketi bu geçişi değiştirmez.
- **Next.js Multi-Zones (URL'ye göre ayrı Next.js uygulamaları):** Next.js'in resmi yolu. Ama bölgeler arası geçiş tam sayfa yüklemesidir ve kenar çubuğu her bölgede paket olarak tekrar eder; tek kabuk ve çalışma anı yükleme bu iki bedeli de ödetmez.
- **Derleme anı paket (modül npm paketi olur, panel derlenirken içeri alınır):** tek derleme ve tip denetimi verir, ama ürün kendi takviminde yayımlayamaz; her modül sürümü panelin yeniden derlenmesi ve yayımlanması demek.
- **iframe:** en güçlü yalıtım, ama her çerçeve kendi React'ini ve stilini taşır, ortak menü ve erişilebilirlik zorlaşır. Yalnız başkasının kodu için (karar 7).

## Kaynaklar

- Module Federation çalışma anı: https://module-federation.io/guide/runtime/index.html
- Module Federation, `shared` ve `import: false`: https://module-federation.io/configure/shared.html
- Module Federation Next.js sayfası: https://module-federation.io/integrations/framework/nextjs/
- module-federation/core#3153: https://github.com/module-federation/core/issues/3153
- Rsbuild eklentisi: https://module-federation.io/integrations/build-tool/rsbuild.html
- Rspack SubresourceIntegrityPlugin: https://rspack.rs/plugins/subresource-integrity-plugin
- Vinext: https://github.com/cloudflare/vinext
- Next.js Multi-Zones: https://nextjs.org/docs/app/guides/multi-zones
- Capital One: https://www.capitalone.com/tech/software-engineering/loosely-coupled-micro-frontends-with-nodejs/
- JPMorgan (React Advanced 2022): https://gitnation.com/contents/using-es-modules-based-micro-frontends-to-enable-distributed-development
- Zalando lojistik portalı: https://engineering.zalando.com/posts/2024/10/building-modular-portal-with-webpack-module-federation.html
- American Express One App: https://github.com/americanexpress/one-app
- Shopify yönetici uzantıları: https://shopify.dev/docs/api/admin-extensions/latest
- Atlassian Forge Custom UI: https://developer.atlassian.com/platform/forge/custom-ui/iframe
- W3C Subresource Integrity: https://www.w3.org/TR/SRI/
