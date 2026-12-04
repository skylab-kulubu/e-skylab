'use strict';
// Consumer-driven contract check of the RabbitMQ event catalog (ADR-0071, 2026-12-04 addendum).
//
// A consumer's AsyncAPI receive messages are its contract. Both ways are checked:
//   - every example a producer sends of its own events (type com.yildizskylab.<namespace>., the
//     entry's "namespace" or else its name: a copy it sends again, such as core's delayed retry of
//     a Keycloak event, is the other producer's) whose type a consumer subscribes to (one of its
//     receive messages takes the type) is taken by that message: its headers and payload schemas,
//     the same content mode. A consumer subscribes to the types it needs; a type no consumer takes
//     is a warning, not a failure (AsyncAPI: a send needs no receiver);
//   - every example a consumer receives is valid against the producer's send message of that type,
//     so a producer that narrows what it sends (an enum, a required field) is caught.
//
// Documents (docs/events/contracts.json): a "local" one is this repository's file; any other is
// read from its repository's main and must have the pinned SHA-256 (a different digest fails: the
// pin, and a consumer's copy, are updated; a file main does not have yet is a warning, the first
// set-up). Modes:
//   (none)              e-skylab's pull requests and pushes.
//   --use <name>=<file> a producer's own pull request (the event-contract action): <name>'s
//                       candidate document instead of main's, checked against its consumers' main;
//                       only the pairs with <name>, digests not enforced.
//   --nightly           also: a consumer's copies of producer documents (its "copies" manifest) must
//                       have the digest of the producer's main file, and every product's copy of
//                       this tool ("toolCopies") must be byte for byte this one.
// Usage: node contracts.cjs <docs/events/contracts.json> [--use name=file | --nightly]
const crypto = require('node:crypto');
const fs = require('node:fs');
const path = require('node:path');
const { Parser, DiagnosticSeverity } = require('@asyncapi/parser');
const Ajv = require('ajv');
const addFormats = require('ajv-formats');

const STRUCTURED = 'application/cloudevents+json';
const TOOL_FILES = ['check.cjs', 'package.json', 'package-lock.json'];
const rawUrl = (repo, file) => `https://raw.githubusercontent.com/${repo}/main/${file}`;
const sha256 = (text) => crypto.createHash('sha256').update(text).digest('hex');

const failures = [];
const warn = (text) => console.log(`  warning ${text}`);

async function fetchText(repo, file) {
  const res = await fetch(rawUrl(repo, file));
  if (res.status === 404) return null;
  if (!res.ok) throw new Error(`${repo}:${file} answered ${res.status}`);
  return Buffer.from(await res.arrayBuffer()).toString('utf8');
}

// The entry's document: null when it cannot be read yet (the first set-up).
async function load(entry, root, opts) {
  if (opts.use && opts.use.name === entry.name) return fs.readFileSync(opts.use.file, 'utf8');
  if (entry.local) return fs.readFileSync(path.join(root, entry.path), 'utf8');
  const text = await fetchText(entry.repo, entry.path);
  if (text === null) {
    warn(`${entry.name}: ${entry.repo} main has no ${entry.path} yet`);
    return null;
  }
  if (sha256(text) !== entry.sha256) {
    const msg = `${entry.name}: ${entry.repo} main's ${entry.path} has SHA-256 ${sha256(text)}, not the pinned ${entry.sha256}`;
    if (opts.use) warn(msg);
    else failures.push(msg);
  }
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

const exampleType = (m, ex) => (structured(m.contentType) ? (ex.payload || {}).type : ex.headers.cloudEvents_type);

// The namespace of producer name's own events: the entry's "namespace", or else its name (two
// processes of one product, such as SkyMail's back end and its Exchange worker, share one).
const namespaces = {};

// Whether type is producer name's own event (com.yildizskylab.<namespace>.).
const ownType = (name, type) => typeof type === 'string'
  && type.startsWith(`com.yildizskylab.${namespaces[name] || name}.`);

// The messages and examples of name's own events among what it sends.
const ownExamples = (name, messages) => messages
  .map((m) => ({ ...m, examples: m.examples.filter((ex) => ownType(name, exampleType(m, ex))) }))
  .filter((m) => m.examples.length);

// Whether a message takes this type: the const, enum or pattern of its type attribute.
function takesType(message, type) {
  const schema = structured(message.contentType)
    ? ((message.payload || {}).properties || {}).type
    : ((message.headers || {}).properties || {}).cloudEvents_type;
  if (!schema || typeof type !== 'string') return false;
  if ('const' in schema) return schema.const === type;
  if (Array.isArray(schema.enum)) return schema.enum.includes(type);
  if (schema.pattern) return new RegExp(schema.pattern).test(type);
  return false;
}

function valid(schema, value) {
  const ajv = new Ajv({ strict: false, allErrors: true, addUsedSchema: false });
  addFormats(ajv);
  const check = ajv.compile(schema);
  return check(value) ? null : ajv.errorsText(check.errors);
}

// Every example of the "from" messages is taken by a "to" message of its type. subscribed: the
// "to" side takes only the types it has a message for (a producer's examples against a
// consumer); a type it does not take is skipped and put in taken's complement (taken, a Set,
// collects the types some message took).
function checkWay(label, from, to, toName, subscribed = false, taken = null) {
  let n = 0;
  for (const m of from) {
    for (const ex of m.examples) {
      const where = `${label} ${m.id} example ${ex.name}`;
      const type = exampleType(m, ex);
      const candidates = to.filter((t) => takesType(t, type));
      if (candidates.length === 0) {
        if (!subscribed) failures.push(`${where}: no message of ${toName} takes type ${type}`);
        continue;
      }
      if (taken) taken.add(type);
      const problems = [];
      const ok = candidates.some((t) => {
        const why = [];
        if (structured(t.contentType) !== structured(m.contentType)) why.push(`content mode ${m.contentType} is not ${t.contentType}`);
        const p = t.payload && valid(t.payload, ex.payload);
        if (p) why.push(`payload against ${t.id}: ${p}`);
        const h = t.headers && valid(t.headers, ex.headers);
        if (h) why.push(`headers against ${t.id}: ${h}`);
        problems.push(...why);
        return why.length === 0;
      });
      if (!ok) failures.push(`${where}: ${problems.join('; ')}`);
      n++;
    }
  }
  return n;
}

async function nightly(manifest, root, producers) {
  for (const c of manifest.consumers) {
    if (!c.copies) continue;
    const text = await fetchText(c.repo, c.copies);
    if (text === null) {
      warn(`${c.name}: ${c.repo} main has no ${c.copies} yet`);
      continue;
    }
    for (const copy of JSON.parse(text).producers) {
      const producer = Object.values(producers).find((p) => p.entry.repo === copy.repo && p.entry.path === copy.path)
        || Object.values(producers).find((p) => p.entry.local && copy.repo === manifest.repository && p.entry.path === copy.path);
      const current = producer && producer.text !== null ? producer.text : await fetchText(copy.repo, copy.path);
      if (current === null) {
        warn(`${c.name} copy ${copy.file}: ${copy.repo} main has no ${copy.path} yet`);
      } else if (sha256(current) !== copy.sha256) {
        failures.push(`${c.name} copy ${copy.file}: ${copy.repo} main's ${copy.path} has SHA-256 ${sha256(current)}, the copy ${copy.sha256}`);
      }
    }
  }
  for (const t of manifest.toolCopies || []) {
    for (const file of TOOL_FILES) {
      const theirs = await fetchText(t.repo, `${t.path}/${file}`);
      if (theirs === null) {
        warn(`${t.repo}: main has no ${t.path}/${file} yet`);
      } else if (theirs !== fs.readFileSync(path.join(root, 'tools/asyncapi', file), 'utf8')) {
        failures.push(`${t.repo}:${t.path}/${file} is not e-skylab's tools/asyncapi/${file}`);
      }
    }
  }
}

(async () => {
  const args = process.argv.slice(2);
  const manifestFile = args[0];
  const useArg = args.indexOf('--use') >= 0 ? args[args.indexOf('--use') + 1] : null;
  const opts = { nightly: args.includes('--nightly'), use: null };
  if (!manifestFile || (args.includes('--use') && !/^[^=]+=.+$/.test(useArg || ''))) {
    console.error('usage: node contracts.cjs <contracts.json> [--use name=file | --nightly]');
    process.exit(2);
  }
  if (useArg) {
    const [name, ...file] = useArg.split('=');
    opts.use = { name, file: file.join('=') };
  }
  const root = path.resolve(path.dirname(manifestFile), '../..');
  const manifest = JSON.parse(fs.readFileSync(manifestFile, 'utf8'));
  if (opts.use && !manifest.producers.some((p) => p.name === opts.use.name)) {
    throw new Error(`${opts.use.name} is not a producer of ${manifestFile}`);
  }
  const producers = {};
  for (const p of manifest.producers) if (p.namespace) namespaces[p.name] = p.namespace;
  for (const p of manifest.producers) {
    const text = await load(p, root, opts);
    producers[p.name] = { entry: p, text, messages: text === null ? null : messagesOf(await parse(p.name, text), 'send') };
  }
  for (const c of manifest.consumers) {
    const names = c.receives.filter((n) => !opts.use || n === opts.use.name);
    if (names.length === 0) continue;
    const text = await load(c, root, opts);
    if (text === null) continue;
    const receives = messagesOf(await parse(c.name, text), 'receive');
    for (const name of names) {
      const producer = producers[name];
      if (!producer) {
        failures.push(`${c.name}: receives from ${name}, which the manifest does not list`);
        continue;
      }
      if (producer.messages === null) continue;
      producer.taken = producer.taken || new Set();
      const sent = checkWay(`${name} ->`, ownExamples(name, producer.messages), receives, c.name, true, producer.taken);
      console.log(`${name} -> ${c.name}: ${sent} example(s) taken`);
    }
    // The other way: each receive example against the send messages of the producers it names.
    const sending = names.flatMap((n) => (producers[n] && producers[n].messages) || []);
    if (sending.length) {
      // A receive example belongs to a producer by its type's prefix (com.yildizskylab.<producer>.).
      const ours = (type) => names.some((n) => ownType(n, type));
      const expected = receives
        .map((r) => ({ ...r, examples: r.examples.filter((ex) => !opts.use || ours(exampleType(r, ex))) }))
        .filter((r) => r.examples.length);
      const back = checkWay(`${c.name} <-`, expected, sending, names.join(', '));
      console.log(`${c.name} <- ${names.join(', ')}: ${back} example(s) sent as expected`);
    }
  }
  // A producer's own type no consumer takes (from any producer: a delayed retry's copy of a type
  // another process of the namespace sends counts): published for whoever subscribes later.
  const takenAny = new Set(Object.values(producers).flatMap((p) => [...(p.taken || [])]));
  for (const [name, p] of Object.entries(producers)) {
    if (!p.taken || p.messages === null) continue;
    const types = new Set(ownExamples(name, p.messages).flatMap((m) => m.examples.map((ex) => exampleType(m, ex))));
    for (const type of types) if (!takenAny.has(type)) warn(`${name}: no consumer takes ${type}`);
  }
  if (opts.nightly) await nightly(manifest, root, producers);
  for (const f of failures) console.error(`ERROR ${f}`);
  if (failures.length) process.exit(1);
  console.log('contracts: every producer example is taken by its consumers, and every consumer example is sent');
})().catch((err) => {
  console.error(err.message || err);
  process.exit(1);
});
