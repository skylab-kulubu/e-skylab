// Sayfayı derler: kaynak/ + Scalar paketi + yazı tipleri → dist/.
// Kök yalnız index.html; öbür her dosya /belge/ altında, içerik özetli adla (uzun önbellek).
// Kullanım: node derle.mjs [--kaynaklar ../../docs/api/services.json] [--cikti dist]
import crypto from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
const arg = (name, def) => {
  const i = process.argv.indexOf(name);
  return i > 0 ? process.argv[i + 1] : def;
};
const kaynaklarYolu = path.resolve(arg('--kaynaklar', path.join(here, '../../docs/api/services.json')));
const cikti = path.resolve(arg('--cikti', path.join(here, 'dist')));
const src = path.join(here, 'kaynak');

const kaynaklar = JSON.parse(fs.readFileSync(kaynaklarYolu, 'utf8')).sources;
for (const k of kaynaklar) {
  if (!/^[a-z0-9-]+$/.test(k.slug) || !k.label || !k.title || !/^\/[A-Za-z0-9/._-]+$/.test(k.url)) {
    throw new Error(`geçersiz kaynak: ${JSON.stringify(k)}`);
  }
}
if (kaynaklar.filter((k) => k.default).length !== 1) throw new Error('tam bir default kaynak olmalı');

fs.rmSync(cikti, { recursive: true, force: true });
fs.mkdirSync(path.join(cikti, 'belge'), { recursive: true });

const adlar = {};
function yaz(ad, icerik) {
  const ozet = crypto.createHash('sha256').update(icerik).digest('hex').slice(0, 12);
  const ext = path.extname(ad);
  const son = `${path.basename(ad, ext)}.${ozet}${ext}`;
  fs.writeFileSync(path.join(cikti, 'belge', son), icerik);
  adlar[ad] = `/belge/${son}`;
  return adlar[ad];
}
const yerlestir = (metin) => metin.replace(/\{\{([a-z0-9.-]+)\}\}/g, (_, ad) => {
  if (!adlar[ad]) throw new Error(`bilinmeyen dosya: ${ad}`);
  return adlar[ad];
});

// Scalar standalone paketi (kaynak haritası imaja girmez)
const paketYolu = (ad) => path.join(here, 'node_modules', ad);
const scalarDir = path.join(paketYolu('@scalar/api-reference'), 'dist/browser');
yaz('scalar.js', fs.readFileSync(path.join(scalarDir, 'standalone.js'), 'utf8').replace(/\n\/\/# sourceMappingURL=.*$/m, '\n'));

// Yazı tipleri: @fontsource CSS'leri birleşir, dosyalar özetli adla kopyalanır.
const fontlar = [
  ['@fontsource/space-grotesk', ['400', '500', '600', '700']],
  ['@fontsource/space-mono', ['400', '700']],
];
let fontCss = '';
for (const [paket, agirliklar] of fontlar) {
  const dir = paketYolu(paket);
  for (const a of agirliklar) {
    fontCss += fs.readFileSync(path.join(dir, `${a}.css`), 'utf8').replace(/url\(\.\/files\/([^)]+)\)/g, (_, f) => {
      return `url(${yaz(f, fs.readFileSync(path.join(dir, 'files', f)))})`;
    });
  }
}
yaz('yazi-tipleri.css', fontCss);

for (const f of ['favicon.svg', 'skylab-isaret-maske.svg', 'skylab-logo-tam-acik.svg', 'skylab-logo-tam-koyu.svg', 'on.js', 'tr.js']) {
  yaz(f, fs.readFileSync(path.join(src, f)));
}
yaz('skylab-scalar.css', yerlestir(fs.readFileSync(path.join(src, 'skylab-scalar.css'), 'utf8')));
const belge = fs.readFileSync(path.join(src, 'belge.js'), 'utf8');
if (!belge.includes('/*KAYNAKLAR*/[]')) throw new Error('belge.js: KAYNAKLAR yeri yok');
const liste = kaynaklar.map(({ slug, label, title, url, default: d }) => ({ slug, label, title, url, default: Boolean(d) }));
yaz('belge.js', belge.replace('/*KAYNAKLAR*/[]', JSON.stringify(liste)));

fs.writeFileSync(path.join(cikti, 'index.html'), yerlestir(fs.readFileSync(path.join(src, 'index.html'), 'utf8')));
console.log(`derlendi: ${cikti} (${Object.keys(adlar).length} varlık, ${kaynaklar.length} kaynak)`);
