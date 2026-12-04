# OpenAPI kapısı

Servislerin OpenAPI belgelerini ADR-0102'deki belge sözleşmesine karşı sınayan
kural seti ve ortak eylem (`.github/actions/openapi-gate`). Kurallar tek yerde,
bu dizinde durur; servisler kopya tutmaz.

## Ne denetlenir

| Adım | Araç | Sonuç |
| --- | --- | --- |
| Belge koddan yeniden üretilir, depodakiyle karşılaştırılır | servisin kendi üreticisi (`generate` girdisi) | Fark kırmızı |
| Geçerlilik ve sözleşme | Redocly CLI (`redocly.yaml`, `sozlesme.cjs`) | Hata kırmızı |
| Kırılan değişiklik ve operationId değişimi, hedef dalın belgesine karşı | oasdiff `breaking`, `operation-ids.cjs` | Uyarı: iş özeti ve tek PR yorumu, kırmızı değil |

Sözleşme kuralları (`sozlesme/*`):

- `openapi-3-1`: `openapi: 3.1.x`.
- `operation-id-camel-case`: `operationId` camelCase fiil + nesne. Varlık ve teklik Redocly'nin `operation-operationId` ve `operation-operationId-unique` kurallarında.
- `security-schemes`: `keycloak` (oauth2, yalnız `authorizationCode`) ve `keycloakApp` (oauth2, yalnız `clientCredentials`).
- `operation-security-explicit`: her işlemde `security` açık (kök düzeyindeki yetmez); yalnız bu iki şema; `keycloakApp` istenen client rolünü kapsam olarak yazar.
- `application-permission-badge`: `keycloakApp` kullanan işlem `x-badges` içinde `Uygulama izni (yalnız servis hesabı)` ve açıklamada `Kişinin token'ı rolü taşısa da 403 alır` cümlesini taşır.
- `operation-tags`: her işlemin en az bir etiketi var.
- `no-hidden-paths`: yolda `metrics` ya da `internal` parçası yok.
- `relative-servers`: en az bir `servers` girdisi var ve hepsi göreli (`/v1`).

Rota kapsama (kayıtlı her rota belgede ya da gizli listede) servisin kendi Go testidir; bu eylem onu koşmaz.

## Servisten çağırma

```yaml
jobs:
  openapi:
    runs-on: ubuntu-latest
    timeout-minutes: 5
    permissions:
      contents: read
      pull-requests: write # kırılma yorumu için; yoksa yalnız iş özeti
    steps:
      - uses: actions/checkout@v7
      - uses: actions/setup-go@v6
        with:
          go-version-file: go.mod
      - uses: skylab-kulubu/e-skylab/.github/actions/openapi-gate@<e-skylab main commit SHA>
        with:
          document: docs/openapi.json
          generate: make docs
          generated: docs
```

Eylem e-skylab main'indeki bir commit'in tam SHA'sına sabitlenir (dal ya da `@main` değil).
Kurallar değişince servisler sabiti kendi PR'larıyla günceller.

## Yerelde

```bash
npm ci --prefix tools/openapi --ignore-scripts
node tools/openapi/test/calistir.cjs
REDOCLY_TELEMETRY=off tools/openapi/node_modules/.bin/redocly lint --config tools/openapi/redocly.yaml <belge.json>
```

`test/calistir.cjs` iyi belgeyi (`test/iyi.json`) ve ondan türetilen her kötü örneği
beklenen kurallarla sınar. `test/kirilan.json` eylemin kendi testinde kırılma uyarısı
örneğidir (yeşil kalır).
