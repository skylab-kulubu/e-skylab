# Katkı rehberi

Bu depo SKY LAB platformunun belge merkezidir. Ürün koduna katkı o ürünün
deposuna gider ([depo kataloğu](docs/repositories.md)); burada mimari kararlar,
ortak alan dili, kataloglar ve yerel kurulum değişir.

## Değişiklik nasıl gelir

- Her değişiklik PR ile gelir; `main`'e doğrudan yazılmaz. PR squash'la
  birleşir.
- Değişikliği `origin/main`'in güncel hâline göre yaz. Birkaç PR aynı dosyaya
  (özellikle `CONTEXT.md`, `docs/adr/README.md`) dokunabilir; birleşmeden önce
  `main`'i dalına al ve çakışmayı çöz.
- Açık PR'ları gör: `gh pr list -R skylab-kulubu/e-skylab`.

## Dil

- Belgeler Türkçedir: README'ler, ADR'ler (0056'dan beri), katkı ve kurulum
  belgeleri. Eski İngilizce ADR'ler olduğu gibi kalır.
- `CONTEXT.md` İngilizce yazılır; her terimin Türkçe karşılığı parantezde durur.
- Dosya adları ve kod İngilizcedir.
- Kısa ve işlevsel yaz: ne karar verildi, neden, ne değişir.

## Commit ve PR başlığı

[Conventional Commits](https://www.conventionalcommits.org/) öneki ve Türkçe
açıklama:

```text
docs: ADR 0101 servisler arası uçlar /v1'de, uygulama izniyle korunur; CONTEXT
docs: ADR 0060 eki — Place'ten çıkış e-skylab oturumunu da kapatır
ci: hızlı kurulumun compose denetimi
```

Önekler: `docs` (belge ve ADR), `ci` (iş akışları ve denetimler), `chore`
(bakım), `fix` (araçlardaki hata). PR başlığı squash commit'in başlığı olur.

## ADR yazmak

**Ne zaman.** Birden fazla ürünü etkileyen ya da geri dönmesi pahalı bir karar.
Tek ürünün iç kararı o ürünün deposunda kalır.

**Numara.** `origin/main`'deki en büyük numaranın bir fazlası. Açık PR'larda
ayrılmış numaralara da bak; aynı numarayı iki PR alırsa sonra birleşen kendi
numarasını yükseltir. Birleşmiş bir ADR'nin numarası değişmez; boş kalan
numaralar doldurulmaz.

**Dosya.** `docs/adr/NNNN-<kararı-söyleyen-ingilizce-kebab-ad>.md`.

**Biçim.** Son ADR'lerden birini örnek al
([ADR 0108](docs/adr/0108-the-admin-panel-is-a-shell-that-loads-product-admin-modules-at-runtime-with-module-federation.md)):

1. Frontmatter: `status: accepted` (yerine yenisi geldiyse `superseded`).
2. Başlık kararın kendisidir, tek cümle.
3. Bağlam: neden şimdi, ne sorun.
4. `## Karar`: numaralı maddeler; kuralın kendisi ve gerekçesi. Kararı kimin
   verdiği yazılmaz.
5. `## Consequences`: değişen ürünler, bağlı ADR'ler, geçiş.
6. `## Endüstri uygulamasıyla karşılaştırma`: **Uyanlar** ve **Sapmalar**;
   her sapma adıyla ve gerekçesiyle.
7. `## Considered Options` ve gerekiyorsa `## Kaynaklar`.

**Değiştirmek.** Kabul edilmiş bir ADR yeniden yazılmaz. Kararı genişleten ya
da düzelten değişiklik sona `## Ek (YYYY-AA-GG): …` olarak eklenir ve başlığın
altına kısa bir güncelleme notu konur. Kararın tamamen yerine geçen karar yeni
bir ADR olur; eskisinin durumu `superseded` olur ve yenisine bağlanır.

**Aynı PR'da.** [ADR dizinine](docs/adr/README.md) satır; yeni ya da anlamı
değişen terim [`CONTEXT.md`](CONTEXT.md)'ye; etkilenen ADR'lere ek.

## Public depo kuralları

Bu depo herkese açıktır. Belgeye, commit'e ve PR'a şunlar girmez:

- sır, parola, token, anahtar (örnekte bile gerçeğe benzeyen değer);
- IP adresi, iç sunucu ya da servis adı, SSH adresi, port düzeni;
- kişisel veri (üyelerin adı, e-postası, telefonu);
- ortama özel ayar değerleri.

Yerel kurulumun demo sırları depoya girmez; `scripts/quickstart-secrets.sh`
her bilgisayarda yeniden üretir.

## Yerel kurulum ve denetimler

- Platformu yerelde kurmak: [deploy/quickstart](deploy/quickstart/README.md).
- `deploy/quickstart` ya da `scripts/quickstart-secrets.sh` değişirse CI compose
  dosyasını, JSON'ları ve betiği denetler (`.github/workflows/quickstart.yml`).
