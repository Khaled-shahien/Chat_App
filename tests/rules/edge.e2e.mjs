// End-to-end check of the deployed dev backend: Firebase rules + Supabase Edge Functions.
// Creates three throwaway users, exercises media-url and notify, then deletes the users.
// Run from tests/rules: node edge.e2e.mjs   (needs network; uses the dev project only)
import { readFileSync } from 'node:fs';
import { randomBytes, randomUUID } from 'node:crypto';
import assert from 'node:assert/strict';
import { deleteApp, initializeApp } from 'firebase/app';
import { createUserWithEmailAndPassword, deleteUser, getAuth } from 'firebase/auth';
import { doc, getFirestore, serverTimestamp, writeBatch } from 'firebase/firestore';

const options = readFileSync('../../lib/firebase_options_dev.dart', 'utf8');
const androidBlock = options.slice(options.indexOf('static const FirebaseOptions android'));
const pick = (k) => androidBlock.match(new RegExp(`${k}: '([^']+)'`))[1];
const config = { apiKey: pick('apiKey'), projectId: pick('projectId'), appId: pick('appId') };
const FN = 'https://rgsqetlqpqfcnjpjiqzm.supabase.co/functions/v1';

const results = [];
const check = async (name, fn) => {
  try { await fn(); results.push(['PASS', name]); } catch (e) { results.push(['FAIL', name, e.message]); }
};

async function makeUser(label) {
  const app = initializeApp(config, `${label}-${randomUUID()}`);
  const auth = getAuth(app);
  const email = `e2e-${label}-${randomBytes(4).toString('hex')}@example.test`;
  const { user } = await createUserWithEmailAndPassword(auth, email, randomBytes(18).toString('base64url'));
  return { app, user, db: getFirestore(app), token: () => user.getIdToken() };
}

async function call(fnName, u, body) {
  const res = await fetch(`${FN}/${fnName}`, {
    method: 'POST',
    headers: { authorization: `Bearer ${await u.token()}`, 'content-type': 'application/json' },
    body: JSON.stringify(body),
  });
  return { status: res.status, body: await res.json().catch(() => ({})) };
}

const users = [];
try {
  const [a, b, c] = [await makeUser('a'), await makeUser('b'), await makeUser('c')];
  users.push(a, b, c);
  const [m0, m1] = [a.user.uid, b.user.uid].sort();
  const cid = `d_${m0}_${m1}`;
  const typingKey = randomBytes(24).toString('base64url');

  await check('A creates a direct chat with B (rules on live project)', async () => {
    const batch = writeBatch(a.db);
    batch.set(doc(a.db, 'conversations', cid), {
      type: 'direct', directKey: `${m0}_${m1}`, memberIds: [m0, m1], createdBy: a.user.uid,
      createdAt: serverTimestamp(), lastActivityAt: serverTimestamp(), typingKey,
    });
    for (const m of [m0, m1]) {
      batch.set(doc(a.db, `conversations/${cid}/members/${m}`), {
        uid: m, role: 'member', joinedAt: serverTimestamp(), addedBy: a.user.uid,
      });
    }
    await batch.commit();
  });

  const messageId = randomUUID().replaceAll('-', '');
  const png = Buffer.from(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
    'base64',
  );
  let path;

  await check('media-url rejects calls without a token', async () => {
    const res = await fetch(`${FN}/media-url`, { method: 'POST', body: '{}' });
    assert.equal(res.status, 401);
  });

  await check('member gets a signed upload URL and uploads an image', async () => {
    const r = await call('media-url', a, {
      action: 'upload', conversationId: cid, messageId, fileName: 'dot.png',
      contentType: 'image/png', size: png.length,
    });
    assert.equal(r.status, 200, JSON.stringify(r.body));
    path = r.body.path;
    const up = await fetch(r.body.uploadUrl, { method: 'PUT', headers: { 'content-type': 'image/png' }, body: png });
    assert.ok(up.ok, `upload status ${up.status}`);
  });

  await check('non-member cannot get an upload or download URL', async () => {
    const up = await call('media-url', c, {
      action: 'upload', conversationId: cid, messageId, fileName: 'x.png', contentType: 'image/png', size: 10,
    });
    assert.equal(up.status, 403);
    const down = await call('media-url', c, { action: 'download', path });
    assert.equal(down.status, 403);
  });

  await check('rejects disallowed type and oversize upload', async () => {
    const exe = await call('media-url', a, {
      action: 'upload', conversationId: cid, messageId, fileName: 'x.exe', contentType: 'application/x-msdownload', size: 10,
    });
    assert.equal(exe.status, 415);
    const big = await call('media-url', a, {
      action: 'upload', conversationId: cid, messageId, fileName: 'x.png', contentType: 'image/png', size: 20 * 1024 * 1024,
    });
    assert.equal(big.status, 413);
  });

  await check('other member downloads the same bytes via signed URL', async () => {
    const r = await call('media-url', b, { action: 'download', path });
    assert.equal(r.status, 200, JSON.stringify(r.body));
    const bytes = Buffer.from(await (await fetch(r.body.url)).arrayBuffer());
    assert.ok(bytes.equals(png));
  });

  await check('bucket is private (no public URL access)', async () => {
    const res = await fetch(`https://rgsqetlqpqfcnjpjiqzm.supabase.co/storage/v1/object/public/chat-media/${path}`);
    assert.ok(res.status >= 400, `public fetch returned ${res.status}`);
  });

  await check('A sends an image message with summary in one batch', async () => {
    const batch = writeBatch(a.db);
    batch.set(doc(a.db, `conversations/${cid}/messages/${messageId}`), {
      senderId: a.user.uid, type: 'image', createdAt: serverTimestamp(),
      attachments: [{ storagePath: path, mime: 'image/png', size: png.length }],
    });
    batch.update(doc(a.db, 'conversations', cid), {
      lastActivityAt: serverTimestamp(),
      lastMessage: { id: messageId, senderId: a.user.uid, type: 'image', preview: '📷 Photo', createdAt: serverTimestamp() },
    });
    await batch.commit();
  });

  await check('notify: only the sender may trigger, non-members rejected', async () => {
    assert.equal((await call('notify', b, { conversationId: cid, messageId })).status, 403);
    assert.equal((await call('notify', c, { conversationId: cid, messageId })).status, 403);
  });

  await check('notify: sender call succeeds (reads Firestore with service account)', async () => {
    const r = await call('notify', a, { conversationId: cid, messageId });
    assert.equal(r.status, 200, JSON.stringify(r.body));
    assert.equal(r.body.sent, 0); // B has no registered device yet
  });

  await check('notify: second call is deduplicated', async () => {
    const r = await call('notify', a, { conversationId: cid, messageId });
    assert.equal(r.status, 200);
    assert.equal(r.body.duplicate, true);
  });
} finally {
  for (const u of users) {
    await deleteUser(u.user).catch(() => {});
    await deleteApp(u.app).catch(() => {});
  }
}

for (const r of results) console.log(r.join(' | '));
const failed = results.filter((r) => r[0] === 'FAIL').length;
console.log(`${results.length - failed}/${results.length} passed`);
process.exit(failed ? 1 : 0);
