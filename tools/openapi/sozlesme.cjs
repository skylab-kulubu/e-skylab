'use strict';
// SKY LAB OpenAPI belge sözleşmesi (ADR-0102 karar 7). Redocly CLI eklentisi;
// kurallar redocly.yaml'da "sozlesme/<ad>" adıyla açılır.

const ROZET = 'Uygulama izni (yalnız servis hesabı)';
const KISI_403 = "Kişinin token'ı rolü taşısa da 403 alır";
const SEMALAR = ['keycloak', 'keycloakApp'];
const GIZLI_PARCALAR = ['metrics', 'internal'];

function yolSegmentleri(yol) {
  return yol.split('/').filter(Boolean).map((s) => s.toLowerCase());
}

// 1. openapi: 3.1.x
function OpenApi31() {
  return {
    Root(root, ctx) {
      if (typeof root.openapi !== 'string' || !/^3\.1\.\d+$/.test(root.openapi)) {
        ctx.report({
          message: `Belge OpenAPI 3.1.x olmalı (bulunan: ${root.openapi ?? 'yok'}).`,
          location: ctx.location.child(['openapi']),
        });
      }
    },
  };
}

// 2. operationId camelCase (varlık ve teklik Redocly'nin kendi kurallarında).
function OperationIdCamelCase() {
  return {
    Operation(op, ctx) {
      if (typeof op.operationId === 'string' && !/^[a-z][a-zA-Z0-9]*$/.test(op.operationId)) {
        ctx.report({
          message: `operationId camelCase olmalı (fiil + nesne, ör. listEvents): "${op.operationId}".`,
          location: ctx.location.child(['operationId']),
        });
      }
    },
  };
}

// 3. İki güvenlik şeması: keycloak (authorization code) ve keycloakApp (client credentials).
function SecuritySchemes() {
  return {
    Root(root, ctx) {
      const semalar = (root.components && root.components.securitySchemes) || {};
      const beklenen = { keycloak: 'authorizationCode', keycloakApp: 'clientCredentials' };
      for (const [ad, akis] of Object.entries(beklenen)) {
        const sema = semalar[ad];
        const yer = ctx.location.child(['components', 'securitySchemes']);
        if (!sema) {
          ctx.report({ message: `components.securitySchemes.${ad} yok.`, location: yer.key() });
          continue;
        }
        if (sema.type !== 'oauth2' || !sema.flows || !sema.flows[akis]) {
          ctx.report({
            message: `${ad} şeması oauth2 ve yalnız ${akis} akışı olmalı.`,
            location: yer.child([ad]),
          });
        } else if (Object.keys(sema.flows).length !== 1) {
          ctx.report({
            message: `${ad} şemasında yalnız ${akis} akışı olmalı.`,
            location: yer.child([ad, 'flows']),
          });
        }
      }
    },
  };
}

// 4. Her işlemde security açık; yalnız iki şema; keycloakApp rol ister.
function OperationSecurityExplicit() {
  return {
    Operation(op, ctx) {
      if (!Array.isArray(op.security)) {
        ctx.report({
          message: 'İşlemde security açıkça yazılmalı: kişi uçları keycloak, servis uçları keycloakApp ve rolü, herkese açık uçlar [].',
          location: ctx.location.child(['security']).key(),
        });
        return;
      }
      op.security.forEach((gereksinim, i) => {
        for (const [ad, kapsamlar] of Object.entries(gereksinim || {})) {
          if (!SEMALAR.includes(ad)) {
            ctx.report({
              message: `Bilinmeyen güvenlik şeması "${ad}" (yalnız ${SEMALAR.join(', ')}).`,
              location: ctx.location.child(['security', i, ad]).key(),
            });
          }
          if (ad === 'keycloakApp' && (!Array.isArray(kapsamlar) || kapsamlar.length === 0)) {
            ctx.report({
              message: 'keycloakApp istenen client rolünü kapsam olarak yazmalı (ör. members:read).',
              location: ctx.location.child(['security', i, ad]),
            });
          }
        }
      });
    },
  };
}

// 5. Uygulama izni işareti ve açıklama cümlesi.
function ApplicationPermissionBadge() {
  return {
    Operation(op, ctx) {
      const uygulama = Array.isArray(op.security) && op.security.some((g) => g && 'keycloakApp' in g);
      if (!uygulama) return;
      const rozetler = Array.isArray(op['x-badges']) ? op['x-badges'] : [];
      if (!rozetler.some((r) => r && r.name === ROZET)) {
        ctx.report({
          message: `keycloakApp kullanan işlem x-badges içinde "${ROZET}" taşımalı.`,
          location: ctx.location.child(['x-badges']).key(),
        });
      }
      if (typeof op.description !== 'string' || !op.description.includes(KISI_403)) {
        ctx.report({
          message: `keycloakApp kullanan işlemin açıklaması "${KISI_403}" cümlesini taşımalı.`,
          location: ctx.location.child(['description']).key(),
        });
      }
    },
  };
}

// 6. Her işlemde en az bir etiket.
function OperationTags() {
  return {
    Operation(op, ctx) {
      if (!Array.isArray(op.tags) || op.tags.length === 0 || op.tags.some((t) => typeof t !== 'string' || !t.trim())) {
        ctx.report({ message: 'İşlemin en az bir etiketi olmalı.', location: ctx.location.child(['tags']).key() });
      }
    },
  };
}

// 7. /metrics ve /internal belgede yok.
function NoHiddenPaths() {
  return {
    Paths(paths, ctx) {
      for (const yol of Object.keys(paths || {})) {
        const yasak = yolSegmentleri(yol).find((s) => GIZLI_PARCALAR.includes(s));
        if (yasak) {
          ctx.report({
            message: `Yolda "${yasak}" parçası olamaz: ${yol} (gizli rota kodda gizli listede durur).`,
            location: ctx.location.child([yol]).key(),
          });
        }
      }
    },
  };
}

// 8. servers göreli ve en az bir tane.
function RelativeServers() {
  return {
    Root(root, ctx) {
      if (!Array.isArray(root.servers) || root.servers.length === 0) {
        ctx.report({ message: 'Belgede göreli bir servers girdisi olmalı (ör. /v1).', location: ctx.location.child(['servers']).key() });
      }
    },
    Server(server, ctx) {
      const url = server && server.url;
      if (typeof url !== 'string' || !url.startsWith('/') || url.startsWith('//')) {
        ctx.report({
          message: `servers[].url göreli olmalı (/ ile başlar, şema ve host yok): ${url}`,
          location: ctx.location.child(['url']),
        });
      } else if (yolSegmentleri(url).some((s) => GIZLI_PARCALAR.includes(s))) {
        ctx.report({ message: `servers[].url içinde gizli parça olamaz: ${url}`, location: ctx.location.child(['url']) });
      }
    },
  };
}

module.exports = function sozlesme() {
  return {
    id: 'sozlesme',
    rules: {
      oas3: {
        'openapi-3-1': OpenApi31,
        'operation-id-camel-case': OperationIdCamelCase,
        'security-schemes': SecuritySchemes,
        'operation-security-explicit': OperationSecurityExplicit,
        'application-permission-badge': ApplicationPermissionBadge,
        'operation-tags': OperationTags,
        'no-hidden-paths': NoHiddenPaths,
        'relative-servers': RelativeServers,
      },
    },
  };
};

module.exports.ROZET = ROZET;
module.exports.KISI_403 = KISI_403;
