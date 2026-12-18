// Derlenmiş sayfanın testi (CI): dist/'i nginx'teki güvenlik başlıklarıyla sunar, iki sahte belgeyle
// açık/koyu × 1440/375 açar. Kırmızı: dış istek, konsol hatası (CSP ihlali dahil), axe kritik,
// "İ"li İngilizce teknik sözcük, göreli sunucunun sayfa kökenine çözülmemesi, servis seçicinin
// çalışmaması, Uygulama izni işaretinin görünmemesi, giriş bölümünde kimlik doğrulama notunun olmaması.
// Herkese açık adreste "Open in" (yapay zekâ uygulamaları) menüsünün görünmesi de kırmızıdır.
// Kullanım: node test/sayfa.mjs [--ekran <dizin>] [--belgeler <dizin>]   (önce: node derle.mjs; yerelde CHROME_YOLU)
// --belgeler: core.json ve skynotify.json'ın dizini (varsayılan test/ornek). Gerçek sandbox belgeleriyle de koşar:
//   curl -o x/core.json https://sandbox-api.yildizskylab.com/v1/openapi.json (SkyNotify için /api/skynotify/docs/openapi.json).
import fs from 'node:fs';
import http from 'node:http';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { ACIK_AD, ac, axeKritik, sleep, tarayici, uygulamaIzniGorunur, uygulamaIzniIslemi, yanlisBuyukHarf } from './ortak.mjs';

const here = path.dirname(fileURLToPath(import.meta.url));
const dist = path.join(here, '../dist');
const ekranIdx = process.argv.indexOf('--ekran');
const ekran = ekranIdx > 0 ? path.resolve(process.argv[ekranIdx + 1]) : null;
const belgelerIdx = process.argv.indexOf('--belgeler');
const belgeler = belgelerIdx > 0 ? path.resolve(process.argv[belgelerIdx + 1]) : path.join(here, 'ornek');

// Başlıklar nginx ayarından okunur: test, imajın göndereceği CSP ile koşar.
const basliklar = {};
for (const m of fs.readFileSync(path.join(here, '../nginx/guvenlik-basliklari.conf'), 'utf8').matchAll(/^add_header (\S+) "([^"]*)" always;$/gm)) {
  basliklar[m[1]] = m[2];
}
if (!basliklar['Content-Security-Policy']) throw new Error('CSP okunamadı');

const TUR = { '.html': 'text/html; charset=utf-8', '.js': 'text/javascript; charset=utf-8', '.css': 'text/css; charset=utf-8', '.json': 'application/json', '.svg': 'image/svg+xml', '.woff2': 'font/woff2', '.woff': 'font/woff' };
const SPEC = { '/v1/openapi.json': 'core.json', '/api/skynotify/docs/openapi.json': 'skynotify.json' };
const sunucu = http.createServer((req, res) => {
  const p = new URL(req.url, 'http://x').pathname;
  let dosya = null;
  if (p === '/') dosya = path.join(dist, 'index.html');
  else if (p.startsWith('/belge/') && !p.includes('..')) dosya = path.join(dist, p);
  else if (SPEC[p]) dosya = path.join(belgeler, SPEC[p]);
  if (!dosya || !fs.existsSync(dosya)) { res.writeHead(404, basliklar); res.end(); return; }
  res.writeHead(200, { ...basliklar, 'content-type': TUR[path.extname(dosya)] || 'application/octet-stream' });
  fs.createReadStream(dosya).pipe(res);
});
await new Promise((r) => sunucu.listen(0, '127.0.0.1', r));
const base = `http://127.0.0.1:${sunucu.address().port}`;

// Uygulama izni işaretli ilk SkyNotify işlemi (belgenin kendisinden; sahte belgede de gerçek belgede de).
const izinli = uygulamaIzniIslemi(JSON.parse(fs.readFileSync(path.join(belgeler, 'skynotify.json'), 'utf8')));
if (!izinli) throw new Error('SkyNotify belgesinde Uygulama izni işaretli işlem yok');

const hatalar = [];
const kontrol = (kosul, mesaj) => { if (!kosul) hatalar.push(mesaj); };
const browser = await tarayici();
try {
  for (const scheme of ['light', 'dark']) {
    for (const width of [1440, 375]) {
      const ad = `${scheme === 'dark' ? 'koyu' : 'acik'}-${width}`;
      const { ctx, page, dis, hatalar: konsol } = await ac(browser, `${base}/?scheme=${scheme}`, { scheme, width });
      kontrol(Object.keys(dis).length === 0, `${ad}: dış istek ${JSON.stringify(dis)}`);
      kontrol((await page.evaluate(() => document.documentElement.dataset.scheme)) === scheme, `${ad}: tema ${scheme} değil`);
      const kritik = await axeKritik(page);
      kontrol(kritik.length === 0, `${ad}: axe kritik ${JSON.stringify(kritik)}`);
      const buyuk = await yanlisBuyukHarf(page);
      kontrol(!buyuk, `${ad}: yanlış büyük harf "${buyuk}"`);
      if (ekran) { fs.mkdirSync(ekran, { recursive: true }); await page.screenshot({ path: path.join(ekran, `yeni-${ad}.png`) }); }

      // Göreli sunucu (/v1) sayfa kökenine çözülür: kod örneğinde tam adres görünür.
      if (width === 1440 && scheme === 'light') {
        const html = await page.content();
        kontrol(html.includes(`${base}/v1`), 'göreli sunucu sayfa kökenine çözülmedi');
      }

      // Giriş bölümü: kimlik doğrulama notu ve bu ortamın OpenID discovery adresi.
      const giris = page.locator('.scalar-app .introduction-section .sl-giris').first();
      kontrol(await giris.isVisible().catch(() => false), `${ad}: giriş bölümünde kimlik doğrulama notu yok`);
      kontrol((await giris.innerText().catch(() => '')).includes('/realms/e-skylab/.well-known/openid-configuration'),
        `${ad}: giriş bölümünde OpenID discovery adresi yok`);

      // Servis seçici: SkyNotify sekmesi, Uygulama izni işareti (işleme gidilir; Scalar tembel çizer).
      const sekme = page.locator('a.sl-tab', { hasText: 'SkyNotify' }).filter({ visible: true }).first();
      await sekme.click();
      await page.waitForURL(/api=skynotify/);
      await page.locator('.scalar-app h1', { hasText: 'SkyNotify' }).first().waitFor({ timeout: 30000 });
      await sleep(1200);
      const izin = await uygulamaIzniGorunur(page, izinli);
      kontrol(izin === true, `${ad}: Uygulama izni işareti görünmüyor (${izin})`);
      kontrol(Object.keys(dis).length === 0, `${ad} (SkyNotify): dış istek ${JSON.stringify(dis)}`);
      if (ekran && width === 1440) {
        await page.evaluate(() => window.scrollBy(0, -120));
        await sleep(400);
        await page.screenshot({ path: path.join(ekran, `yeni-${ad}-uygulama-izni.png`) });
      }
      kontrol(konsol.length === 0, `${ad}: konsol hatası ${JSON.stringify(konsol)}`);
      await ctx.close();
    }
  }

  // Canlıdaki gibi herkese açık adreste: Scalar'ın "Open in" menüsü (yapay zekâ uygulamaları) çizilir ama görünmez.
  {
    const { ctx, page } = await ac(browser, `http://${ACIK_AD}:${sunucu.address().port}/?api=skynotify`);
    await uygulamaIzniGorunur(page, izinli);
    const menu = page.locator('.scalar-app .operation-open-in-button');
    const cizildi = await menu.first().waitFor({ state: 'attached', timeout: 15000 }).then(() => true, () => false);
    kontrol(cizildi, '"Open in" düğmesi bulunamadı: Scalar sınıf adını değiştirmiş olabilir (skylab-scalar.css §operation-open-in)');
    kontrol((await menu.filter({ visible: true }).count()) === 0, '"Open in" düğmesi görünüyor');
    await ctx.close();
  }
} finally {
  await browser.close();
  sunucu.close();
}
if (hatalar.length) {
  console.error(`KIRMIZI (${hatalar.length}):\n- ${hatalar.join('\n- ')}`);
  process.exit(1);
}
console.log('sayfa: açık/koyu × 1440/375 geçti (dış istek 0, konsol hatası 0, axe kritik 0)');
