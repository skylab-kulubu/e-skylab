# API kataloğu

SKY LAB'ın dışarıdan çağrılabilen HTTP uçlarının dizini ([ADR-0102](../adr/0102-the-api-reference-lives-at-the-api-root-and-each-service-serves-its-own-openapi-document.md)). Belgenin
kendisi her servisin kendi OpenAPI 3.1 belgesidir; servis onu kendi ikilisinden
sunar. Belge sayfası `api.yildizskylab.com/`'da (sandbox:
`sandbox-api.yildizskylab.com/`) bu belgeleri çalışma anında okur, kopya tutmaz.

## Kaynaklar

Sayfanın kaynak listesi [`services.json`](services.json)'dur; sayfa derlenirken
oradan alınır. Adresler sayfanın kökenine göredir, production ve sandbox aynı
listeyi kullanır.

| Servis | Belge | Sahibi |
| --- | --- | --- |
| core | `/v1/openapi.json` | [`core-backend`](https://github.com/skylab-kulubu/core-backend) |
| SkyNotify | `/api/skynotify/docs/openapi.json` | [`skynotify-backend`](https://github.com/skylab-kulubu/skynotify-backend) |

Forms, inscribed ve etkinlik uygulamaları sahibi belgeyi production'da sunarsa
listeye eklenir ([ADR-0102](../adr/0102-the-api-reference-lives-at-the-api-root-and-each-service-serves-its-own-openapi-document.md)).

## Belge sözleşmesi

[ADR-0102](../adr/0102-the-api-reference-lives-at-the-api-root-and-each-service-serves-its-own-openapi-document.md)'deki belge sözleşmesinin kısa hâli. Makinece sınanabilen kısmı ortak eylem
[`openapi-gate`](../../.github/actions/openapi-gate) denetler
([`tools/openapi`](../../tools/openapi/README.md)).

1. `openapi: 3.1.x`.
2. Her işlemde servis içinde tekil, `camelCase` fiil + nesne `operationId`.
3. İki güvenlik şeması: `keycloak` (kişi girişi, authorization code) ve
   `keycloakApp` (Uygulama izni, client credentials; kapsam adı Keycloak client
   rolü).
4. Her işlemde `security` açık: kişi uçları `keycloak`, servisler arası uçlar
   `keycloakApp` ve rolü, herkese açık uçlar `[]`.
5. `keycloakApp` kullanan işlem `x-badges` içinde "Uygulama izni (yalnız servis
   hesabı)" işaretini ve açıklamasında "Kişinin token'ı rolü taşısa da 403 alır"
   cümlesini taşır.
6. Her işlemin kökte açıklamasıyla tanımlı, Türkçe en az bir etiketi var.
7. Yolda `/metrics` ya da `/internal` yok; gizli rotalar kodda tek listede.
8. `servers` göreli (`/v1`, `/api/skynotify/v1`); OAuth adresleri servisin
   issuer'ından.
9. JSON gövdeli her hata `application/problem+json`, şeması `Problem`
   (RFC 9457).

## Sayfadan deneme

"Dene", Keycloak'ın public `api-docs` istemcisiyle kişinin kendi hesabıyla
yapılır (authorization code + PKCE S256). Token kişinin core ve SkyNotify
rollerini taşır; yeni hak doğmaz. Token ayrıca kişinin grup yollarını taşır
(`api-docs-groups` kapsamı): core ekip haklarını gruplardan okur; 30 grubun
üstünde liste yerine aşım işareti gelir ve core grupları Keycloak'tan okur
([ADR-0058](../adr/0058-admin-panel-keeps-tokens-on-its-server.md), [ADR-0059](../adr/0059-authorization-follows-the-microsoft-model.md)). Uygulama izni ya da yönetici token'ı isteyen uçlar
sayfadan denenemez, 403 döner.

## Sayfa

[`apps/api-docs`](../../apps/api-docs): Scalar, SKY LAB teması, nginx ayarı,
imaj ve testler. İmaj `ghcr.io/skylab-kulubu/e-skylab-api-docs`; main'de bir kez
derlenir (`sha-<7>`, `sandbox`), production'a yeniden derlenmeden terfi eder.

### Yeni kaynak eklemek

1. Servis belgesini sözleşmeye uydurur ve herkese açık, kimliksiz bir uçtan
   sunar; CI'ında `openapi-gate` koşar.
2. `services.json`'a bir satır (`slug`, `label`, `title`, `url`, `owner`).
3. Bu sayfadaki tablo.
