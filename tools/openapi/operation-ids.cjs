'use strict';
// İki OpenAPI belgesi arasında operationId değişimlerini listeler (ADR-0102 karar 7.2:
// operationId değişimi kırılan değişikliktir). Kırmızı yapmaz; satırları yazar.
// Kullanım: node operation-ids.cjs <taban.json> <aday.json>
const fs = require('node:fs');

const METOTLAR = ['get', 'put', 'post', 'delete', 'options', 'head', 'patch', 'trace'];

function islemler(belge) {
  const m = new Map();
  for (const [yol, oge] of Object.entries(belge.paths || {})) {
    for (const metot of METOTLAR) {
      if (oge && oge[metot]) m.set(`${metot.toUpperCase()} ${yol}`, oge[metot].operationId);
    }
  }
  return m;
}

function farklar(taban, aday) {
  const a = islemler(taban);
  const b = islemler(aday);
  const satirlar = [];
  for (const [islem, eski] of a) {
    if (!b.has(islem)) continue; // kaldırılan işlem oasdiff'te raporlanır
    const yeni = b.get(islem);
    if (eski !== yeni) satirlar.push(`${islem}: operationId "${eski ?? '-'}" → "${yeni ?? '-'}"`);
  }
  return satirlar;
}

if (require.main === module) {
  const [taban, aday] = process.argv.slice(2);
  if (!taban || !aday) {
    console.error('kullanım: node operation-ids.cjs <taban.json> <aday.json>');
    process.exit(2);
  }
  const oku = (p) => JSON.parse(fs.readFileSync(p, 'utf8'));
  for (const s of farklar(oku(taban), oku(aday))) console.log(s);
}

module.exports = { farklar };
