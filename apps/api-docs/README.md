# API belge sayfası

`api.yildizskylab.com/` ([ADR-0102](../../docs/adr/0102-the-api-reference-lives-at-the-api-root-and-each-service-serves-its-own-openapi-document.md)). Kaynak listesi ve sözleşme:
[`docs/api`](../../docs/api/README.md).

| Yer | Ne |
| --- | --- |
| `kaynak/` | `index.html`, yapılandırma (`belge.js`), Türkçe metinler (`tr.js`), tema (`skylab-scalar.css`), logo |
| `derle.mjs` | `dist/`: kökte yalnız `index.html`, öbür her şey `/belge/` altında içerik özetli adla |
| `nginx/` | Sunucu ayarı, güvenlik başlıkları ve içerik güvenlik politikası |
| `test/` | `sayfa.mjs` (CI), `duman.mjs` (canlı adrese karşı), sahte belgeler `ornek/` |

Sayfa dışarıya istek atmaz: Scalar'ın telemetrisi, yapay zekâ asistanı, istek
vekili ve yazı tipleri kapalı; paket, yazı tipleri ve logo imajın içinde. Test
yerel olmayan her isteği sayar ve kırmızı yapar.

Yerelde:

```bash
npm ci --ignore-scripts
node derle.mjs
CHROME_YOLU="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" node test/sayfa.mjs --ekran test-sonuc
```

Gerçek belgelerle: `--belgeler <dizin>` (içinde `core.json`, `skynotify.json`; örn. sandbox'un
`/v1/openapi.json` ve `/api/skynotify/docs/openapi.json` yanıtları).

İmaj (deponun kökünden): `docker build -f apps/api-docs/Dockerfile .`
