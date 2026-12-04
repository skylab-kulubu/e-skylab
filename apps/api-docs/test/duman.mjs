// Canlı duman testi: node test/duman.mjs https://sandbox-api.yildizskylab.com
// Sayfa açılır, belge çizilir; dış istek 0 (Keycloak'a da gidilmez, giriş yok), konsol hatası 0,
// CSP başlığı var. Çıkış 0 geçti, 1 kaldı.
import { ac, tarayici } from './ortak.mjs';

const base = (process.argv[2] || '').replace(/\/$/, '');
if (!/^https?:\/\/[a-z0-9.-]+(:\d+)?$/.test(base)) { console.error('kullanım: node test/duman.mjs <kök adres>'); process.exit(2); }
const browser = await tarayici();
let sonuc = 1;
try {
  const { page, dis, hatalar, yanit } = await ac(browser, `${base}/`);
  const csp = yanit.headers()['content-security-policy'] || '';
  const ad = await page.locator('.scalar-app h1').first().innerText();
  const sorun = [];
  if (yanit.status() !== 200) sorun.push(`durum ${yanit.status()}`);
  if (!csp.includes("default-src 'none'")) sorun.push('CSP yok');
  if (Object.keys(dis).length) sorun.push(`dış istek ${JSON.stringify(dis)}`);
  if (hatalar.length) sorun.push(`konsol hatası ${hatalar.length}: ${hatalar[0]}`);
  if (sorun.length) console.log(`DUMAN KALDI: ${sorun.join('; ')}`);
  else { console.log(`DUMAN GEÇTİ: ${base}/ 200, CSP var, dış istek 0, konsol hatası 0, belge "${ad}"`); sonuc = 0; }
} catch (e) {
  console.log(`DUMAN KALDI: ${String(e).split('\n')[0]}`);
} finally {
  await browser.close();
}
process.exit(sonuc);
