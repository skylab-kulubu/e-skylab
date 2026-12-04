'use strict';
// Consumer-driven contract check of the RabbitMQ event catalog (ADR-0071, 2026-12-04 addendum).
// A consumer's AsyncAPI receive messages are its contract: every example of every producer it
// receives from must be accepted by one of them (the consumer message whose CloudEvents type
// matches, its headers and payload schemas, the same content mode). The documents come from the
// repositories at the refs docs/events/contracts.json pins ("local": this repository's file).
// With --drift (the nightly run) it also fails when a pinned file differs on the repository's main,
// for the manifest's refs and for the copies a consumer keeps (its "copies" manifest): the ref, and
// the consumer's copy, are then updated.
// Usage: node contracts.cjs <docs/events/contracts.json> [--drift]
const fs = require('node:fs');
const path = require('node:path');
const { Parser, DiagnosticSeverity } = require('@asyncapi/parser');
const Ajv = require('ajv');
const addFormats = require('ajv-formats');

const STRUCTURED = 'application/cloudevents+json';
const raw = (repo, ref, file) => `https://raw.githubusercontent.com/${repo}/${ref}/${file}`;

async function fetchText(url) {
  const res = await fetch(url);
  if (res.status === 404) return null;
  if (!res.ok) throw new Error(`${url} answered ${res.status}`);
  return res.text();
}

async function load(entry, root) {
  if (entry.local) return fs.readFileSync(path.join(root, entry.path), 'utf8');
  if (!/^[0-9a-f]{40}$/.test(entry.ref || '')) throw new Error(`${entry.name}: ref is not a full commit SHA`);
  const text = await fetchText(raw(entry.repo, entry.ref, entry.path));
  if (text === null) throw new Error(`${entry.name}: ${entry.repo}@${entry.ref}:${entry.path} not found`);
  return text;
}

async function parse(name, text) {
  const { document, diagnostics } = await new Parser().parse(text);
  const errors = diagnostics.filter((d) => d.severity === DiagnosticSeverity.Error);
  if (!document || errors.length) throw new Error(`${name}: ${errors.map((e) => e.message).join('; ') || 'unparsable'}`);
  return document;
}

const structured = (contentType) => (contentType || '').toLowerCase().startsWith(STRUCTURED);

function messagesOf(document, action) {
  const ops = action === 'send' ? document.operations().filterBySend() : document.operations().filterByReceive();
  const seen = new Map();
  for (const op of ops) for (const m of op.messages().all()) seen.set(m.id() || m.name(), m);
  return [...seen.values()].map((m) => ({
    id: m.id() || m.name(),
    contentType: m.contentType() || document.defaultContentType(),
    headers: m.hasHeaders() ? m.headers().json() : null,
    payload: m.hasPayload() ? m.payload().json() : null,
    examples: m.examples().all().map((e) => ({ name: e.name(), headers: e.headers() || {}, payload: e.payload() })),
  }));
}

function exampleType(contentType, example) {
  return structured(contentType) ? (example.payload || {}).type : example.headers.cloudEvents_type;
}

// Whether a consumer message takes this type: the const, enum or pattern of its type attribute.
function takesType(consumer, type) {
  const schema = structured(consumer.contentType)
    ? ((consumer.payload || {}).properties || {}).type
    : ((consumer.headers || {}).properties || {}).cloudEvents_type;
  if (!schema || typeof type !== 'string') return false;
  if ('const' in schema) return schema.const === type;
  if (Array.isArray(schema.enum)) return schema.enum.includes(type);
  if (schema.pattern) return new RegExp(schema.pattern).test(type);
  return false;
}

function validator(schema) {
  const ajv = new Ajv({ strict: false, allErrors: true, addUsedSchema: false });
  addFormats(ajv);
  return ajv.compile(schema);
}

async function drift(entry, failures) {
  if (entry.local || !entry.repo) return;
  const pinned = await fetchText(raw(entry.repo, entry.ref, entry.path));
  const main = await fetchText(raw(entry.repo, 'main', entry.path));
  if (main === null) {
    console.log(`  warning ${entry.name}: ${entry.repo} main has no ${entry.path} yet`);
  } else if (pinned !== main) {
    failures.push(`${entry.name}: ${entry.repo} main's ${entry.path} moved past the pinned ref ${entry.ref.slice(0, 12)}`);
  }
}

(async () => {
  const manifestFile = process.argv[2];
  const withDrift = process.argv.includes('--drift');
  if (!manifestFile) {
    console.error('usage: node contracts.cjs <contracts.json> [--drift]');
    process.exit(2);
  }
  const root = path.resolve(path.dirname(manifestFile), '../..');
  const manifest = JSON.parse(fs.readFileSync(manifestFile, 'utf8'));
  const failures = [];
  const producers = {};
  for (const p of manifest.producers) {
    producers[p.name] = { entry: p, messages: messagesOf(await parse(p.name, await load(p, root)), 'send') };
  }
  for (const c of manifest.consumers) {
    const receives = messagesOf(await parse(c.name, await load(c, root)), 'receive');
    for (const name of c.receives) {
      const producer = producers[name];
      if (!producer) {
        failures.push(`${c.name}: receives from ${name}, which the manifest does not list`);
        continue;
      }
      let checked = 0;
      for (const m of producer.messages) {
        for (const ex of m.examples) {
          const label = `${name} ${m.id} example ${ex.name} -> ${c.name}`;
          const type = exampleType(m.contentType, ex);
          const candidates = receives.filter((r) => takesType(r, type));
          if (candidates.length === 0) {
            failures.push(`${label}: no receive message of ${c.name} takes type ${type}`);
            continue;
          }
          const problems = [];
          const ok = candidates.some((r) => {
            const why = [];
            if (structured(r.contentType) !== structured(m.contentType)) why.push(`content mode ${m.contentType} is not ${r.contentType}`);
            if (r.payload && !validator(r.payload)(ex.payload)) why.push(`payload against ${r.id}`);
            if (r.headers && !validator(r.headers)(ex.headers)) why.push(`headers against ${r.id}`);
            problems.push(...why);
            return why.length === 0;
          });
          if (!ok) failures.push(`${label}: ${problems.join('; ')}`);
          checked++;
        }
      }
      console.log(`${name} -> ${c.name}: ${checked} example(s)`);
    }
    if (withDrift) {
      await drift(c, failures);
      if (c.copies) {
        const copies = JSON.parse(await load({ ...c, path: c.copies }, root));
        for (const p of copies.producers) await drift({ name: `${c.name} copy ${p.file}`, ...p }, failures);
      }
    }
  }
  if (withDrift) for (const p of manifest.producers) await drift(p, failures);
  for (const f of failures) console.error(`ERROR ${f}`);
  if (failures.length) process.exit(1);
  console.log('contracts: every producer example is taken by its consumers');
})().catch((err) => {
  console.error(err.message || err);
  process.exit(1);
});
