// Sayfa testlerinin ortak parçaları: tarayıcı, dış istek sayımı, konsol hataları, axe, büyük harf.
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { chromium } from 'playwright-core';

const here = path.dirname(fileURLToPath(import.meta.url));
export const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const axeSrc = fs.readFileSync(path.join(here, '../node_modules/axe-core/axe.min.js'), 'utf8');

// lang="tr" altında İngilizce teknik sözcük büyük harfe çevrilirse "i" "İ" olur (SPEC §3).
const YANLIS_BUYUK = /\b(STR[İ]NG|[İ]NTEGER|OPT[İ]ONAL|REQU[İ]RED|OPT[İ]ONS|B[İ]NARY|UR[İ]|EMA[İ]L|UU[İ]D|DATE-T[İ]ME|NULLABLE|L[İ]M[İ]T|[İ]DS?)\b/;

export async function tarayici() {
  return chromium.launch({ executablePath: process.env.CHROME_YOLU || undefined, headless: true });
}

// Sayfayı açar; yerel olmayan her isteği engeller ve sayar.
export async function ac(browser, url, { scheme = 'light', width = 1440, izinliKokenler = [] } = {}) {
  const ctx = await browser.newContext({
    viewport: { width, height: width < 768 ? 812 : 900 },
    deviceScaleFactor: width < 768 ? 2 : 1,
    colorScheme: scheme, isMobile: width < 768, hasTouch: width < 768, locale: 'tr-TR',
  });
  const page = await ctx.newPage();
  const kok = new URL(url).origin;
  const dis = {};
  const hatalar = [];
  await page.route('**/*', (route) => {
    const u = new URL(route.request().url());
    if (u.origin === kok || izinliKokenler.includes(u.origin) || u.protocol === 'data:' || u.protocol === 'blob:') return route.continue();
    dis[u.host] = (dis[u.host] || 0) + 1;
    return route.abort();
  });
  page.on('pageerror', (e) => hatalar.push(String(e).slice(0, 300)));
  page.on('console', (m) => { if (m.type() === 'error') hatalar.push(m.text().slice(0, 300)); });
  const yanit = await page.goto(url, { waitUntil: 'load', timeout: 60000 });
  await page.locator('.scalar-app h1').first().waitFor({ state: 'attached', timeout: 30000 });
  await sleep(1500);
  return { ctx, page, dis, hatalar, yanit };
}

export async function axeKritik(page) {
  await page.evaluate(axeSrc); // CDP ile; sayfanın CSP'si satır içi betiği engeller
  const r = await page.evaluate(async () => {
    // eslint-disable-next-line no-undef
    const s = await axe.run(document, { runOnly: { type: 'tag', values: ['wcag2a', 'wcag2aa', 'wcag21a', 'wcag21aa'] } });
    return s.violations.map((v) => ({ id: v.id, impact: v.impact, n: v.nodes.length }));
  });
  return r.filter((v) => v.impact === 'critical');
}

export async function yanlisBuyukHarf(page) {
  const metin = await page.evaluate(() => document.querySelector('.scalar-app')?.innerText || '');
  const m = metin.match(YANLIS_BUYUK);
  return m ? m[0] : null;
}
