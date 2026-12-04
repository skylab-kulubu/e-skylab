// SKY LAB API belge sayfası: üst çubuk ve Scalar kurulumu (ADR-0102).
// Dışarıya istek yok: telemetri, yapay zekâ asistanı, MCP, geliştirici araçları, Scalar yazı
// tipleri ve istek vekili kapalı. "Dene" isteği doğrudan sayfanın kökenine gider; giriş Keycloak'ın
// api-docs istemcisiyle (authorization code + PKCE S256). Kaynak listesi derlemede
// docs/api/services.json'dan gelir.
(function () {
  var root = document.documentElement;
  var SOURCES = /*KAYNAKLAR*/[];
  var q = new URLSearchParams(location.search);
  var current = q.get('api');
  if (!SOURCES.some(function (s) { return s.slug === current; })) {
    current = (SOURCES.filter(function (s) { return s.default; })[0] || SOURCES[0]).slug;
  }

  document.querySelector('.sl-base').textContent = location.host;

  function link(slug) {
    var u = new URL(location.href);
    u.search = '';
    u.searchParams.set('api', slug);
    u.hash = '';
    return u;
  }

  // Servis seçici: geniş ekranda sekmeler, dar ekranda ikinci satırda sekmeler; ikisi de ?api= bağlantısı.
  var select = document.getElementById('sl-service');
  SOURCES.forEach(function (s) {
    var o = document.createElement('option');
    o.value = s.slug; o.textContent = s.label; o.selected = s.slug === current;
    select.appendChild(o);
  });
  select.addEventListener('change', function () { location.assign(link(select.value).toString()); });
  document.querySelectorAll('.sl-tabs').forEach(function (nav) {
    SOURCES.forEach(function (s) {
      var a = document.createElement('a');
      var u = link(s.slug);
      a.href = u.pathname + u.search; a.className = 'sl-tab'; a.textContent = s.label;
      if (s.slug === current) a.setAttribute('aria-current', 'page');
      nav.appendChild(a);
    });
  });

  // Tema düğmesi
  var btn = document.getElementById('sl-theme');
  var SUN = '<svg viewBox="0 0 24 24" width="18" height="18" aria-hidden="true"><circle cx="12" cy="12" r="4.5" fill="none" stroke="currentColor" stroke-width="1.8"/><path d="M12 2.5v2.2M12 19.3v2.2M2.5 12h2.2M19.3 12h2.2M5.3 5.3l1.6 1.6M17.1 17.1l1.6 1.6M5.3 18.7l1.6-1.6M17.1 6.9l1.6-1.6" stroke="currentColor" stroke-width="1.8" stroke-linecap="round"/></svg>';
  var MOON = '<svg viewBox="0 0 24 24" width="18" height="18" aria-hidden="true"><path d="M20 14.5A8.5 8.5 0 0 1 9.5 4a8.5 8.5 0 1 0 10.5 10.5Z" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linejoin="round"/></svg>';
  function paintButton() {
    var dark = root.dataset.scheme === 'dark';
    btn.setAttribute('aria-label', dark ? 'Açık temaya geç' : 'Koyu temaya geç');
    btn.title = btn.getAttribute('aria-label');
    btn.innerHTML = dark ? SUN : MOON;
  }
  paintButton();

  var config = {
    sources: SOURCES.map(function (s) {
      return { title: s.title, slug: s.slug, url: s.url, default: s.slug === current, agent: { disabled: true } };
    }),
    theme: 'none',
    withDefaultFonts: false,
    forceDarkModeState: root.dataset.scheme,
    hideDarkModeToggle: true,
    telemetry: false,
    agent: { disabled: true },
    mcp: { disabled: true },
    showDeveloperTools: 'never',
    documentDownloadType: 'json',
    hideClientButton: true,
    persistAuth: false,
    showExtensions: [],
    localization: { locale: 'tr', direction: 'ltr', translations: window.SKYLAB_TR },
    featuredClients: ['shell/curl', 'js/fetch', 'python/requests', 'go/native'],
    defaultHttpClient: { targetKey: 'shell', clientKey: 'curl' },
    setPageTitle: function (i) { return i.title ? i.title + ' · SKY LAB API' : 'SKY LAB API'; },
    authentication: {
      preferredSecurityScheme: 'keycloak',
      securitySchemes: {
        keycloak: { flows: { authorizationCode: {
          'x-scalar-client-id': 'api-docs', 'x-usePkce': 'SHA-256', selectedScopes: ['openid'],
          'x-scalar-redirect-uri': location.origin + '/',
        } } },
      },
    },
  };
  var app = Scalar.createApiReference('#app', config);

  btn.addEventListener('click', function () {
    var next = root.dataset.scheme === 'dark' ? 'light' : 'dark';
    root.dataset.scheme = next;
    root.style.colorScheme = next;
    try { localStorage.setItem('sl-scheme', next); } catch (e) { /* özel pencere: yalnız bu oturum */ }
    config.forceDarkModeState = next;
    app.updateConfiguration(config);
    paintButton();
  });

  // Büyük harf: sayfa lang="tr"; CSS'te Scalar'ın text-transform'ları kapalı (skylab-scalar.css).
  // HTTP yöntem etiketlerine lang="en" verilir (OPTIONS → OPTİONS olmasın).
  // Scalar'ın iki erişilebilirlik açığı (axe "critical") burada kapatılır: aria-expanded'sız
  // combobox ve adsız simge düğmesi.
  var METHOD = /^(get|post|put|patch|delete|del|options|head|trace|query)$/i;
  var pending = false;
  function patch() {
    pending = false;
    girisEkle();
    var els = document.querySelectorAll('#app span:not([lang]), #app div:not([lang])');
    for (var i = 0; i < els.length; i++) {
      var e = els[i];
      if (e.childElementCount === 0 && METHOD.test(e.textContent.trim())) e.setAttribute('lang', 'en');
    }
    var combos = document.querySelectorAll('#app [role="combobox"]:not([aria-expanded])');
    for (var j = 0; j < combos.length; j++) combos[j].setAttribute('aria-expanded', 'false');
    var btns = document.querySelectorAll('#app button:not([aria-label]):not([aria-labelledby]):not([title])');
    for (var k = 0; k < btns.length; k++) {
      if (!btns[k].textContent.trim()) btns[k].setAttribute('aria-label', 'Ayrıntıları aç ya da kapat');
    }
    // Uygulama izni işareti (x-badges, renksiz): temadaki işaret biçimi .badge-colored'a bağlı.
    var badges = document.querySelectorAll('#app .badge:not(.badge-colored)');
    for (var b = 0; b < badges.length; b++) {
      if (badges[b].textContent.trim() === 'Uygulama izni (yalnız servis hesabı)') badges[b].classList.add('badge-colored');
    }
  }
  // Giriş bölümü: kimlik doğrulama ve OpenID discovery adresi, belgenin kendi açıklamasının altında.
  // Scalar bölümü yeniden çizerse (servis değişimi) yeniden eklenir.
  var REALM = location.hostname.indexOf('sandbox-') === 0 ? 'e-skylab-sandbox' : 'e-skylab';
  var DISCOVERY = 'https://e.yildizskylab.com/realms/' + REALM + '/.well-known/openid-configuration';
  function girisBolumu() {
    var s = document.createElement('section');
    s.className = 'sl-giris';
    s.setAttribute('aria-labelledby', 'sl-giris-baslik');
    var h = document.createElement('h2');
    h.id = 'sl-giris-baslik'; h.textContent = 'Kimlik doğrulama';
    var p1 = document.createElement('p');
    p1.textContent = 'Kişi uçları Keycloak erişim token’ıyla çağrılır: OAuth 2.0 authorization code + PKCE (S256). ' +
      'Bu sayfadaki “Dene” girişi api-docs istemcisini kullanır; token yalnız senin core ve SkyNotify haklarını taşır.';
    var p2 = document.createElement('p');
    p2.textContent = '“Uygulama izni” işaretli uçlar yalnız servis hesabının token’ıyla (client credentials) çalışır; kişi token’ı 403 alır.';
    var p3 = document.createElement('p');
    p3.appendChild(document.createTextNode('OpenID discovery: '));
    var c = document.createElement('code');
    c.textContent = DISCOVERY;
    p3.appendChild(c);
    s.appendChild(h); s.appendChild(p1); s.appendChild(p2); s.appendChild(p3);
    return s;
  }
  function girisEkle() {
    var intro = document.querySelector('#app .introduction-section');
    if (!intro || intro.querySelector('.sl-giris')) return;
    var yer = intro.querySelector('.introduction-description');
    if (yer) yer.appendChild(girisBolumu());
  }

  new MutationObserver(function () {
    if (!pending) { pending = true; requestAnimationFrame(patch); }
  }).observe(document.getElementById('app'), { childList: true, subtree: true, characterData: true });
})();
