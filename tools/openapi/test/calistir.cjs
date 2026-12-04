'use strict';
// Kural setinin kendi testi: iyi belge yeşil, her kötü örnek beklenen kurallarla kırmızı.
// Kullanım (tools/openapi içinden): node test/calistir.cjs
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');
const { farklar } = require('../operation-ids.cjs');

const KOK = path.resolve(__dirname, '..');
const IYI = require('./iyi.json');
const kopya = () => JSON.parse(JSON.stringify(IYI));

const ornekler = [
  { ad: 'iyi belge', degistir: () => {}, beklenen: [] },
  {
    ad: 'operationId yok',
    degistir: (d) => delete d.paths['/health'].get.operationId,
    beklenen: ['operation-operationId'],
  },
  {
    ad: 'operationId tekil değil',
    degistir: (d) => (d.paths['/health'].get.operationId = 'getMember'),
    beklenen: ['operation-operationId-unique'],
  },
  {
    ad: 'operationId camelCase değil',
    degistir: (d) => (d.paths['/health'].get.operationId = 'Get_health'),
    beklenen: ['sozlesme/operation-id-camel-case'],
  },
  {
    ad: 'security yok',
    degistir: (d) => delete d.paths['/members/{id}'].get.security,
    beklenen: ['security-defined', 'sozlesme/operation-security-explicit'],
  },
  {
    ad: 'kök security var ama işlemde yok',
    degistir: (d) => {
      d.security = [{ keycloak: [] }];
      delete d.paths['/members/{id}'].get.security;
    },
    beklenen: ['sozlesme/operation-security-explicit'],
  },
  {
    ad: 'bilinmeyen şema',
    degistir: (d) => (d.paths['/members/{id}'].get.security = [{ bearer: [] }]),
    beklenen: ['security-defined', 'sozlesme/operation-security-explicit'],
  },
  {
    ad: 'keycloakApp rolsüz',
    degistir: (d) => (d.paths['/members/resolve'].post.security = [{ keycloakApp: [] }]),
    beklenen: ['sozlesme/operation-security-explicit'],
  },
  {
    ad: 'keycloakApp şeması yok',
    degistir: (d) => {
      delete d.components.securitySchemes.keycloakApp;
      d.paths['/members/resolve'].post.security = [{ keycloak: [] }];
    },
    beklenen: ['sozlesme/security-schemes'],
  },
  {
    ad: 'keycloak yanlış akış',
    degistir: (d) => (d.components.securitySchemes.keycloak.flows = { implicit: { authorizationUrl: 'https://e.example.test/a', scopes: {} } }),
    beklenen: ['sozlesme/security-schemes'],
  },
  {
    ad: 'uygulama izni işareti yok',
    degistir: (d) => delete d.paths['/members/resolve'].post['x-badges'],
    beklenen: ['sozlesme/application-permission-badge'],
  },
  {
    ad: 'uygulama izni 403 cümlesi yok',
    degistir: (d) => (d.paths['/members/resolve'].post.description = 'Yalnız servis hesabı.'),
    beklenen: ['sozlesme/application-permission-badge'],
  },
  {
    ad: 'etiket yok',
    degistir: (d) => delete d.paths['/health'].get.tags,
    beklenen: ['operation-tag-defined', 'sozlesme/operation-tags'],
  },
  {
    ad: '/metrics yolu',
    degistir: (d) => {
      d.paths['/metrics'] = { get: { operationId: 'getMetrics', tags: ['Durum'], security: [], responses: { 200: { description: 'x' } } } };
    },
    beklenen: ['sozlesme/no-hidden-paths'],
  },
  {
    ad: '/internal yolu',
    degistir: (d) => {
      d.paths['/internal/members'] = { get: { operationId: 'listInternalMembers', tags: ['Üyeler'], security: [], responses: { 200: { description: 'x' } } } };
    },
    beklenen: ['sozlesme/no-hidden-paths'],
  },
  {
    ad: 'mutlak sunucu adresi',
    degistir: (d) => (d.servers = [{ url: 'https://api.example.test/v1' }]),
    beklenen: ['sozlesme/relative-servers'],
  },
  {
    ad: 'şemasız sunucu adresi',
    degistir: (d) => (d.servers = [{ url: 'api.example.test/v1' }]),
    beklenen: ['sozlesme/relative-servers'],
  },
  {
    ad: 'servers yok',
    degistir: (d) => delete d.servers,
    beklenen: ['sozlesme/relative-servers'],
  },
  {
    ad: 'etiket kökte tanımlı değil',
    degistir: (d) => (d.paths['/health'].get.tags = ['Sağlık']),
    beklenen: ['operation-tag-defined'],
  },
  {
    ad: 'kök etiketin açıklaması yok',
    degistir: (d) => delete d.tags[0].description,
    beklenen: ['tag-description'],
  },
  {
    ad: 'hata gövdesi application/json',
    degistir: (d) => {
      const r = d.paths['/members/{id}'].get.responses['404'];
      r.content = { 'application/json': r.content['application/problem+json'] };
    },
    beklenen: ['sozlesme/problem-responses'],
  },
  {
    ad: 'hata gövdesi başka şema',
    degistir: (d) => {
      d.paths['/members/{id}'].get.responses['404'].content['application/problem+json'].schema = { type: 'string' };
    },
    beklenen: ['sozlesme/problem-responses'],
  },
  {
    ad: 'components/responses üzerinden application/json hata gövdesi',
    degistir: (d) => {
      d.components.responses = {
        Yok: { description: 'Yok', content: { 'application/json': { schema: { $ref: '#/components/schemas/Problem' } } } },
      };
      d.paths['/members/{id}'].get.responses['404'] = { $ref: '#/components/responses/Yok' };
    },
    beklenen: ['sozlesme/problem-responses'],
  },
  {
    ad: 'Problem şeması yok',
    degistir: (d) => {
      delete d.components.schemas.Problem;
      d.paths['/members/{id}'].get.responses['404'] = { description: 'Yok' };
    },
    beklenen: ['sozlesme/problem-responses'],
  },
  {
    ad: 'Problem şemasında status yok',
    degistir: (d) => delete d.components.schemas.Problem.properties.status,
    beklenen: ['sozlesme/problem-responses'],
  },
  {
    ad: 'gövdesiz ve text/html hata yanıtı serbest',
    degistir: (d) => {
      d.paths['/members/{id}'].get.responses['410'] = { description: 'Gitti' };
      d.paths['/members/{id}'].get.responses['400'] = { description: 'Sayfa', content: { 'text/html': {} } };
    },
    beklenen: [],
  },
  {
    ad: 'belirsiz yollar yalnız uyarı',
    degistir: (d) => {
      const op = (operationId) => ({
        operationId,
        tags: ['Üyeler'],
        security: [{ keycloak: [] }],
        parameters: [{ name: operationId === 'getTemplateByKey' ? 'key' : 'id', in: 'path', required: true, schema: { type: 'string' } }],
        responses: { 200: { description: 'x' } },
      });
      d.paths['/templates/by-key/{key}'] = { get: op('getTemplateByKey') };
      d.paths['/templates/{id}/drafts'] = { get: op('listTemplateDrafts') };
    },
    beklenen: ['no-ambiguous-paths'],
    uyari: true,
  },
  {
    ad: 'OpenAPI 3.0',
    degistir: (d) => (d.openapi = '3.0.3'),
    beklenen: ['sozlesme/openapi-3-1'],
  },
];

const gecici = fs.mkdtempSync(path.join(os.tmpdir(), 'openapi-kurallar-'));
const redocly = path.join(KOK, 'node_modules', '@redocly', 'cli', 'bin', 'cli.js');
let hata = 0;

for (const [i, o] of ornekler.entries()) {
  const d = kopya();
  o.degistir(d);
  const dosya = path.join(gecici, `ornek-${i}.json`);
  fs.writeFileSync(dosya, JSON.stringify(d, null, 2));
  const r = spawnSync(process.execPath, [redocly, 'lint', '--config', path.join(KOK, 'redocly.yaml'), '--format=json', dosya], {
    encoding: 'utf8',
    env: { ...process.env, REDOCLY_TELEMETRY: 'off', REDOCLY_SUPPRESS_UPDATE_NOTICE: 'true' },
  });
  let kurallar;
  try {
    kurallar = [...new Set(JSON.parse(r.stdout).problems.map((p) => p.ruleId))].sort();
  } catch (e) {
    console.error(`HATA ${o.ad}: redocly çıktısı okunamadı (çıkış ${r.status})\n${r.stdout}\n${r.stderr}`);
    hata++;
    continue;
  }
  const beklenen = [...o.beklenen].sort();
  // Uyarı kuralları (no-ambiguous-paths) bulgu verir ama çıkışı 0 bırakır.
  const cikisDogru = beklenen.length === 0 || o.uyari ? r.status === 0 : r.status !== 0;
  if (JSON.stringify(kurallar) !== JSON.stringify(beklenen) || !cikisDogru) {
    console.error(`HATA ${o.ad}: beklenen [${beklenen}] (çıkış ${beklenen.length && !o.uyari ? '≠0' : '0'}), bulunan [${kurallar}] (çıkış ${r.status})`);
    hata++;
  } else {
    console.log(`tamam ${o.ad}${beklenen.length ? ` → ${beklenen.join(', ')}` : ''}`);
  }
}

// operationId değişimi raporu
{
  const aday = kopya();
  aday.paths['/members/{id}'].get.operationId = 'readMember';
  const s = farklar(IYI, aday);
  if (s.length !== 1 || !s[0].includes('"getMember" → "readMember"')) {
    console.error(`HATA operationId değişimi: ${JSON.stringify(s)}`);
    hata++;
  } else {
    console.log('tamam operationId değişimi raporlanıyor');
  }
  if (farklar(IYI, kopya()).length !== 0) {
    console.error('HATA operationId değişimi: aynı belgede fark çıktı');
    hata++;
  }
}

fs.rmSync(gecici, { recursive: true, force: true });
if (hata) {
  console.error(`${hata} örnek başarısız`);
  process.exit(1);
}
console.log(`${ornekler.length + 1} örnek tamam`);
