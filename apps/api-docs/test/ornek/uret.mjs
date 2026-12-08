// Testteki sahte belgeleri üretir (core ve SkyNotify'ın OpenAPI belge sözleşmesine uyan küçük örnekleri, ADR-0102).
// Gerçek belgelerin kopyası değildir. Kullanım: node test/ornek/uret.mjs
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
const issuer = 'https://e.yildizskylab.com/realms/e-skylab';
const guvenlik = (roller) => ({
  keycloak: {
    type: 'oauth2', description: 'SKY LAB hesabıyla giriş (kişi adına).',
    flows: { authorizationCode: { authorizationUrl: `${issuer}/protocol/openid-connect/auth`, tokenUrl: `${issuer}/protocol/openid-connect/token`, scopes: {} } },
  },
  keycloakApp: {
    type: 'oauth2', description: 'Uygulama izni (yalnız servis hesabı).',
    flows: { clientCredentials: { tokenUrl: `${issuer}/protocol/openid-connect/token`, scopes: roller } },
  },
});
const problem = {
  type: 'object', description: 'RFC 9457 hata gövdesi.',
  properties: { type: { type: 'string', format: 'uri' }, title: { type: 'string' }, status: { type: 'integer' }, detail: { type: 'string' } },
  required: ['type', 'title', 'status'],
};
const hata = (d) => ({ description: d, content: { 'application/problem+json': { schema: { $ref: '#/components/schemas/Problem' } } } });
const uygulamaIzni = 'Kişinin token\'ı rolü taşısa da 403 alır.';

const core = {
  openapi: '3.1.0',
  info: { title: 'core', version: '1.0.0', description: 'Kulüp, etkinlik, bilet ve üyelik alanı. (Örnek belge: yalnız test.)' },
  servers: [{ url: '/v1' }],
  tags: [{ name: 'Etkinlikler', description: 'Etkinlik kayıtları.' }, { name: 'Üyeler', description: 'Üyelik ve ekipler.' }],
  paths: {
    '/events': {
      get: {
        operationId: 'listEvents', summary: 'Etkinlikleri listele', tags: ['Etkinlikler'], security: [],
        parameters: [{ name: 'limit', in: 'query', required: false, schema: { type: 'integer', minimum: 1, maximum: 100 } }],
        responses: { 200: { description: 'Etkinlikler', content: { 'application/json': { schema: { type: 'array', items: { $ref: '#/components/schemas/Event' } } } } }, 400: hata('Geçersiz istek') },
      },
    },
    '/users/me': {
      get: {
        operationId: 'getMe', summary: 'Kendi hesabını getir', tags: ['Üyeler'], security: [{ keycloak: [] }],
        responses: { 200: { description: 'Hesap', content: { 'application/json': { schema: { $ref: '#/components/schemas/User' } } } }, 401: hata('Giriş yok') },
      },
    },
    '/members/resolve': {
      post: {
        operationId: 'resolveMembers', summary: 'Üyeleri çöz', tags: ['Üyeler'],
        description: `Servisler arası uç. ${uygulamaIzni}`,
        'x-badges': [{ name: 'Uygulama izni (yalnız servis hesabı)' }],
        security: [{ keycloakApp: ['members:read'] }],
        requestBody: { required: true, content: { 'application/json': { schema: { type: 'object', properties: { ids: { type: 'array', items: { type: 'string', format: 'uuid' } } }, required: ['ids'] } } } },
        responses: { 200: { description: 'Üyeler', content: { 'application/json': { schema: { type: 'array', items: { $ref: '#/components/schemas/User' } } } } }, 403: hata('Uygulama izni yok') },
      },
    },
  },
  components: {
    securitySchemes: guvenlik({ 'members:read': 'Üye bilgisini okur.' }),
    schemas: {
      Problem: problem,
      Event: { type: 'object', properties: { id: { type: 'string', format: 'uuid' }, name: { type: 'string' }, startsAt: { type: 'string', format: 'date-time' }, optional: { type: ['string', 'null'] } }, required: ['id', 'name'] },
      User: { type: 'object', properties: { id: { type: 'string', format: 'uuid' }, email: { type: 'string', format: 'email' }, displayName: { type: 'string' } }, required: ['id'] },
    },
  },
};

const skynotify = {
  openapi: '3.1.0',
  info: { title: 'SkyNotify', version: '1.3.0', description: 'Bildirim ve posta gönderimi. (Örnek belge: yalnız test.)' },
  servers: [{ url: '/api/skynotify/v1' }],
  tags: [{ name: 'Gönderimler', description: 'Posta ve bildirim gönderimleri.' }],
  paths: {
    '/sends': {
      post: {
        operationId: 'createSend', summary: 'Gönderim oluştur', tags: ['Gönderimler'],
        description: `Servisler arası uç. ${uygulamaIzni}`,
        'x-badges': [{ name: 'Uygulama izni (yalnız servis hesabı)' }],
        security: [{ keycloakApp: ['notify:send'] }],
        requestBody: { required: true, content: { 'application/json': { schema: { type: 'object', properties: { templateKey: { type: 'string' }, to: { type: 'array', items: { type: 'string', format: 'email' } } }, required: ['templateKey', 'to'] } } } },
        responses: { 202: { description: 'Kuyruğa alındı' }, 403: hata('Uygulama izni yok') },
      },
    },
    '/me/sends': {
      get: {
        operationId: 'listMySends', summary: 'Bana gelen gönderimleri listele', tags: ['Gönderimler'], security: [{ keycloak: [] }],
        responses: { 200: { description: 'Gönderimler', content: { 'application/json': { schema: { type: 'array', items: { type: 'object', properties: { id: { type: 'string' }, subject: { type: 'string' } } } } } } }, 401: hata('Giriş yok') },
      },
    },
  },
  components: { securitySchemes: guvenlik({ 'notify:send': 'Gönderim oluşturur.' }), schemas: { Problem: problem } },
};

fs.writeFileSync(path.join(here, 'core.json'), `${JSON.stringify(core, null, 2)}\n`);
fs.writeFileSync(path.join(here, 'skynotify.json'), `${JSON.stringify(skynotify, null, 2)}\n`);
