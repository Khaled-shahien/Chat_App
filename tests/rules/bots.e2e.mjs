// Throwaway bot users for manual app checks against the dev project.
//   node bots.e2e.mjs create            -> two bots with profiles (saved to .e2e-bots.json, git-ignored)
//   node bots.e2e.mjs send <i> <cid> <text> -> bot i sends a message to conversation cid, then notify
//   node bots.e2e.mjs send-image <i> <cid> <file.jpg> [caption] -> upload via media-url, then message
//   node bots.e2e.mjs upload-retry <i> <cid> <file.jpg> -> upload twice with one message id (lost
//                     response), send it, then ask once more (must be refused)
//   node bots.e2e.mjs fetch-image <i> <cid> -> download the newest image as a member would
//   node bots.e2e.mjs send-voice <i> <cid> <file.m4a> <durationMs> -> upload via media-url, then voice message
//   node bots.e2e.mjs fetch-voice <i> <cid> [out.m4a] -> download the newest voice note as a member would
//   node bots.e2e.mjs send-file <i> <cid> <file> <name> <mime> -> bot i sends a document
//   node bots.e2e.mjs fetch-file <i> <cid> [out] -> download the newest document as a member would
//   node bots.e2e.mjs send-location <i> <cid> <lat> <lng> [accuracy] -> bot i shares a point
//   node bots.e2e.mjs fetch-location <i> <cid> -> print the newest location message
//   node bots.e2e.mjs media <i> <download|delete> <path> -> media-url's answer for one file
//   node bots.e2e.mjs react <i> <cid> <emoji|-> -> bot i reacts to the newest message
//   node bots.e2e.mjs last <i> <cid> -> list preview and newest message as bot i sees them
//   node bots.e2e.mjs pin <i> <cid> <text> -> bot i pins the newest message with that text (prints pins)
//   node bots.e2e.mjs group <i> <name> <uid...> -> bot i creates a group and adds each uid, with event lines
//   node bots.e2e.mjs group-event <i> <promote|demote|rename|leave> [uid|name] -> on bot i's latest group
//   node bots.e2e.mjs forward-files <i> <fromCid> <fromMid> <toCid> -> media-url's answer to copying files
//   node bots.e2e.mjs online <i> <seconds>  -> bot i is online for a while, then stamps last seen
//   node bots.e2e.mjs type <i> <cid> <seconds> -> bot i shows as typing (refreshing every 3 s)
//   node bots.e2e.mjs privacy <i> <online|lastSeen> <everyone|nobody>
//   node bots.e2e.mjs block|unblock <i> <cid> -> bot i blocks / unblocks the other member of a direct chat
//   (<cid> may be latest-group or latest-direct)
//   node bots.e2e.mjs profile-photo <i> <file.jpg|-> -> bot i sets (or with "-" removes) its profile photo
//   node bots.e2e.mjs photo-of <i> <uid> -> media-url's answer when bot i asks for uid's profile photo
//   node bots.e2e.mjs invite <i> <on|off> -> bot i makes (or resets) / turns off its latest group's link
//   node bots.e2e.mjs invite-preview <i> <code> -> what invite-preview answers bot i
//   node bots.e2e.mjs join <i> <code> -> bot i joins the code's group (writes allowed only by the rules)
//   node bots.e2e.mjs bio <i> <text|-> -> bot i sets (or with "-" removes) its bio
//   node bots.e2e.mjs profile-of <i> <uid> -> the public profile fields bot i can read for uid
//   node bots.e2e.mjs receipt <i> <cid> <delivered|read> -> bot i stamps its watermark as the app would
//   node bots.e2e.mjs receipts <i> <cid> -> every member's delivered/read stamps as bot i sees them
//   node bots.e2e.mjs cleanup           -> deletes the bots' profiles, usernames and accounts
import {
  get as dbGet, getDatabase, goOffline, ref as dbRef, remove as dbRemove, serverTimestamp as dbNow, set as dbSet,
} from 'firebase/database';
import { existsSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { randomBytes } from 'node:crypto';
import { deleteApp, initializeApp } from 'firebase/app';
import {
  createUserWithEmailAndPassword, deleteUser, getAuth, signInWithEmailAndPassword,
} from 'firebase/auth';
import {
  collection, deleteDoc, deleteField, doc, getDoc, getDocs, getFirestore, limit, orderBy, query, serverTimestamp, updateDoc,
  where, writeBatch,
} from 'firebase/firestore';

const FILE = new URL('./.e2e-bots.json', import.meta.url);
const options = readFileSync(new URL('../../lib/firebase_options_dev.dart', import.meta.url), 'utf8');
const android = options.slice(options.indexOf('static const FirebaseOptions android'));
const pick = (k) => android.match(new RegExp(`${k}: '([^']+)'`))[1];
const config = {
  apiKey: pick('apiKey'), projectId: pick('projectId'), appId: pick('appId'), databaseURL: 'https://khaledshahien-chat-dev-default-rtdb.europe-west1.firebasedatabase.app',
};

async function session(fn) {
  const app = initializeApp(config, `bots-${randomBytes(3).toString('hex')}`);
  try {
    return await fn(getAuth(app), getFirestore(app));
  } finally {
    await deleteApp(app);
  }
}

const FUNCTIONS = 'https://rgsqetlqpqfcnjpjiqzm.supabase.co/functions/v1';

async function resolveTarget(db, uid, cid) {
  if (cid !== 'latest-group' && cid !== 'latest-direct') return cid;
  const want = cid === 'latest-group' ? 'group' : 'direct';
  const q = query(collection(db, 'conversations'), where('memberIds', 'array-contains', uid),
    orderBy('lastActivityAt', 'desc'), limit(10));
  const hit = (await getDocs(q)).docs.find((d) => d.data().type === want);
  if (!hit) throw new Error(`bot is in no ${want} conversation`);
  return hit.id;
}

async function callFn(user, name, body) {
  const res = await fetch(`${FUNCTIONS}/${name}`, {
    method: 'POST',
    headers: { authorization: `Bearer ${await user.getIdToken()}`, 'content-type': 'application/json' },
    body: JSON.stringify(body),
  });
  return { status: res.status, body: await res.json().catch(() => null) };
}

// Same word index as SearchPolicy.tokensFor in the app (lib/features/chat/domain/search.dart).
function searchTokens(text) {
  const norm = text.toLowerCase().replace(/[\u064B-\u065F\u0670\u0640]/g, '')
    .replace(/[أإآٱ]/g, 'ا').replace(/ى/g, 'ي').replace(/ة/g, 'ه').replace(/ؤ/g, 'و').replace(/ئ/g, 'ي');
  const words = (norm.match(/[\p{L}\p{N}]+/gu) ?? [])
    .filter((w) => [...w].length >= 2).map((w) => w.slice(0, 20));
  const out = new Set(words);
  for (const w of words) for (let n = 2; n < w.length; n++) out.add(w.slice(0, n));
  return [...out].slice(0, 200);
}

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

async function asBot(i, fn) {
  const bot = JSON.parse(readFileSync(FILE, 'utf8'))[Number(i)];
  await session(async (auth, db) => {
    const { user } = await signInWithEmailAndPassword(auth, bot.email, bot.password);
    const rtdb = getDatabase(auth.app);
    try {
      await fn(user, db, rtdb);
    } finally {
      goOffline(rtdb);
    }
  });
}

const [cmd, ...args] = process.argv.slice(2);

if (cmd === 'create') {
  const bots = [];
  for (const label of ['Alpha', 'Beta']) {
    const bot = {
      email: `e2e-bot-${randomBytes(4).toString('hex')}@example.test`,
      password: randomBytes(18).toString('base64url'),
      username: `bot_${label.toLowerCase()}_${randomBytes(2).toString('hex')}`,
      displayName: `Bot ${label}`,
    };
    bot.uid = await session(async (auth, db) => {
      const { user } = await createUserWithEmailAndPassword(auth, bot.email, bot.password);
      const b = writeBatch(db);
      b.set(doc(db, 'usernames', bot.username), { uid: user.uid });
      b.set(doc(db, 'profiles', user.uid), {
        displayName: bot.displayName, username: bot.username, usernameLower: bot.username,
        searchName: bot.displayName.toLowerCase(), updatedAt: serverTimestamp(),
      });
      await b.commit();
      return user.uid;
    });
    bots.push(bot);
    console.log('created', bot.displayName, '@' + bot.username);
  }
  writeFileSync(FILE, JSON.stringify(bots, null, 2));
} else if (cmd === 'send') {
  const [i, cid, text] = args;
  const bot = JSON.parse(readFileSync(FILE, 'utf8'))[Number(i)];
  await session(async (auth, db) => {
    const { user } = await signInWithEmailAndPassword(auth, bot.email, bot.password);
    const target = await resolveTarget(db, user.uid, cid);
    const mid = randomBytes(16).toString('hex');
    const b = writeBatch(db);
    b.set(doc(db, `conversations/${target}/messages/${mid}`), {
      senderId: user.uid, type: 'text', text, createdAt: serverTimestamp(),
      ...(process.env.NO_INDEX ? {} : { searchTokens: searchTokens(text) }),
    });
    b.update(doc(db, 'conversations', target), {
      lastActivityAt: serverTimestamp(),
      lastMessage: { id: mid, senderId: user.uid, type: 'text', preview: text.slice(0, 120), createdAt: serverTimestamp() },
    });
    b.update(doc(db, `conversations/${target}/members/${user.uid}`), { lastReadAt: serverTimestamp() });
    try {
      await b.commit();
    } catch (e) {
      console.log('send rejected:', e.code);
      return;
    }
    const res = await fetch('https://rgsqetlqpqfcnjpjiqzm.supabase.co/functions/v1/notify', {
      method: 'POST',
      headers: { authorization: `Bearer ${await user.getIdToken()}`, 'content-type': 'application/json' },
      body: JSON.stringify({ conversationId: target, messageId: mid }),
    });
    console.log('sent; notify', res.status, await res.text());
  });
} else if (cmd === 'send-image') {
  const [i, cid, file, caption] = args;
  const bot = JSON.parse(readFileSync(FILE, 'utf8'))[Number(i)];
  const bytes = readFileSync(file);
  await session(async (auth, db) => {
    const { user } = await signInWithEmailAndPassword(auth, bot.email, bot.password);
    const target = await resolveTarget(db, user.uid, cid);
    const mid = randomBytes(16).toString('hex');
    const t = await callFn(user, 'media-url', {
      action: 'upload', conversationId: target, messageId: mid, fileName: 'bot.jpg',
      contentType: 'image/jpeg', size: bytes.length,
    });
    if (t.status !== 200) throw new Error(`upload url ${t.status}`);
    const up = await fetch(t.body.uploadUrl, { method: 'PUT', headers: { 'content-type': 'image/jpeg' }, body: bytes });
    if (!up.ok) throw new Error(`upload ${up.status}`);
    const preview = caption ? `📷 ${caption}` : '📷 Photo';
    const b = writeBatch(db);
    b.set(doc(db, `conversations/${target}/messages/${mid}`), {
      senderId: user.uid, type: 'image', createdAt: serverTimestamp(),
      attachments: [{ storagePath: t.body.path, mime: 'image/jpeg', size: bytes.length, width: 1200, height: 800 }],
      ...(caption ? { text: caption } : {}),
    });
    b.update(doc(db, 'conversations', target), {
      lastActivityAt: serverTimestamp(),
      lastMessage: { id: mid, senderId: user.uid, type: 'image', preview, createdAt: serverTimestamp() },
    });
    b.update(doc(db, `conversations/${target}/members/${user.uid}`), { lastReadAt: serverTimestamp() });
    await b.commit();
    const n = await callFn(user, 'notify', { conversationId: target, messageId: mid });
    console.log('image sent', t.body.path, '; notify', n.status, JSON.stringify(n.body));
  });
} else if (cmd === 'upload-retry') {
  const [i, cid, file] = args;
  const bot = JSON.parse(readFileSync(FILE, 'utf8'))[Number(i)];
  const bytes = readFileSync(file);
  await session(async (auth, db) => {
    const { user } = await signInWithEmailAndPassword(auth, bot.email, bot.password);
    const target = await resolveTarget(db, user.uid, cid);
    const mid = randomBytes(16).toString('hex');
    const ask = () => callFn(user, 'media-url', {
      action: 'upload', conversationId: target, messageId: mid, fileName: 'retry.jpg',
      contentType: 'image/jpeg', size: bytes.length,
    });
    const out = [];
    let path;
    for (const attempt of [1, 2]) {
      const t = await ask();
      out.push(`url ${attempt}: ${t.status}`);
      if (t.status !== 200) break;
      path = t.body.path;
      const up = await fetch(t.body.uploadUrl, { method: 'PUT', headers: { 'content-type': 'image/jpeg' }, body: bytes });
      out.push(`put ${attempt}: ${up.status}`);
    }
    if (path) {
      const b = writeBatch(db);
      b.set(doc(db, `conversations/${target}/messages/${mid}`), {
        senderId: user.uid, type: 'image', createdAt: serverTimestamp(), text: 'Retried upload',
        attachments: [{ storagePath: path, mime: 'image/jpeg', size: bytes.length, width: 1200, height: 800 }],
      });
      b.update(doc(db, 'conversations', target), {
        lastActivityAt: serverTimestamp(),
        lastMessage: { id: mid, senderId: user.uid, type: 'image', preview: '📷 Retried upload', createdAt: serverTimestamp() },
      });
      await b.commit();
      const after = await ask();
      out.push(`url after send: ${after.status} ${JSON.stringify(after.body)}`);
    }
    console.log(out.join(' | '));
  });
} else if (cmd === 'fetch-image') {
  const [i, cid] = args;
  const bot = JSON.parse(readFileSync(FILE, 'utf8'))[Number(i)];
  await session(async (auth, db) => {
    const { user } = await signInWithEmailAndPassword(auth, bot.email, bot.password);
    const target = await resolveTarget(db, user.uid, cid);
    const q = query(collection(db, `conversations/${target}/messages`), orderBy('createdAt', 'desc'), limit(20));
    const m = (await getDocs(q)).docs.map((d) => d.data()).find((d) => d.type === 'image');
    if (!m) throw new Error('no image message');
    const a = m.attachments[0];
    const r = await callFn(user, 'media-url', { action: 'download', path: a.storagePath });
    if (r.status !== 200) throw new Error(`download url ${r.status}`);
    const got = Buffer.from(await (await fetch(r.body.url)).arrayBuffer());
    console.log(JSON.stringify({ caption: m.text ?? null, path: a.storagePath, mime: a.mime, size: a.size,
      width: a.width, height: a.height, downloaded: got.length, jpeg: got[0] === 0xff && got[1] === 0xd8 }));
  });
} else if (cmd === 'send-voice') {
  const [i, cid, file, durationMs] = args;
  const bot = JSON.parse(readFileSync(FILE, 'utf8'))[Number(i)];
  const bytes = readFileSync(file);
  await session(async (auth, db) => {
    const { user } = await signInWithEmailAndPassword(auth, bot.email, bot.password);
    const target = await resolveTarget(db, user.uid, cid);
    const mid = randomBytes(16).toString('hex');
    const t = await callFn(user, 'media-url', {
      action: 'upload', conversationId: target, messageId: mid, fileName: 'voice.m4a',
      contentType: 'audio/mp4', size: bytes.length,
    });
    if (t.status !== 200) throw new Error(`upload url ${t.status}`);
    const up = await fetch(t.body.uploadUrl, { method: 'PUT', headers: { 'content-type': 'audio/mp4' }, body: bytes });
    if (!up.ok) throw new Error(`upload ${up.status}`);
    const ms = Number(durationMs);
    const clock = `${Math.floor(ms / 60000)}:${String(Math.floor(ms / 1000) % 60).padStart(2, '0')}`;
    const waveform = Array.from({ length: 40 }, (_, k) => Math.round(30 + 60 * Math.abs(Math.sin(k / 3))));
    const b = writeBatch(db);
    b.set(doc(db, `conversations/${target}/messages/${mid}`), {
      senderId: user.uid, type: 'voice', createdAt: serverTimestamp(),
      attachments: [{ storagePath: t.body.path, mime: 'audio/mp4', size: bytes.length, durationMs: ms, waveform }],
    });
    b.update(doc(db, 'conversations', target), {
      lastActivityAt: serverTimestamp(),
      lastMessage: { id: mid, senderId: user.uid, type: 'voice', preview: `🎤 Voice message (${clock})`, createdAt: serverTimestamp() },
    });
    b.update(doc(db, `conversations/${target}/members/${user.uid}`), { lastReadAt: serverTimestamp() });
    await b.commit();
    const n = await callFn(user, 'notify', { conversationId: target, messageId: mid });
    console.log('voice sent', t.body.path, '; notify', n.status, JSON.stringify(n.body));
  });
} else if (cmd === 'fetch-voice') {
  const [i, cid, out] = args;
  const bot = JSON.parse(readFileSync(FILE, 'utf8'))[Number(i)];
  await session(async (auth, db) => {
    const { user } = await signInWithEmailAndPassword(auth, bot.email, bot.password);
    const target = await resolveTarget(db, user.uid, cid);
    const q = query(collection(db, `conversations/${target}/messages`), orderBy('createdAt', 'desc'), limit(20));
    const m = (await getDocs(q)).docs.map((d) => d.data()).find((d) => d.type === 'voice');
    if (!m) throw new Error('no voice message');
    const a = m.attachments[0];
    const r = await callFn(user, 'media-url', { action: 'download', path: a.storagePath });
    if (r.status !== 200) throw new Error(`download url ${r.status}`);
    const got = Buffer.from(await (await fetch(r.body.url)).arrayBuffer());
    if (out) writeFileSync(out, got);
    console.log(JSON.stringify({ path: a.storagePath, mime: a.mime, size: a.size, durationMs: a.durationMs,
      bars: a.waveform?.length ?? 0, keys: Object.keys(a).join(","), wave: (a.waveform ?? []).slice(0, 8), downloaded: got.length, mp4: got.subarray(4, 8).toString() === 'ftyp' }));
  });
} else if (cmd === 'send-file') {
  const [i, cid, file, name, mime] = args;
  const bot = JSON.parse(readFileSync(FILE, 'utf8'))[Number(i)];
  const bytes = readFileSync(file);
  await session(async (auth, db) => {
    const { user } = await signInWithEmailAndPassword(auth, bot.email, bot.password);
    const target = await resolveTarget(db, user.uid, cid);
    const mid = randomBytes(16).toString('hex');
    const t = await callFn(user, 'media-url', {
      action: 'upload', conversationId: target, messageId: mid, fileName: name, contentType: mime, size: bytes.length,
    });
    if (t.status !== 200) throw new Error(`upload url ${t.status} ${JSON.stringify(t.body)}`);
    const up = await fetch(t.body.uploadUrl, { method: 'PUT', headers: { 'content-type': mime }, body: bytes });
    if (!up.ok) throw new Error(`upload ${up.status}`);
    const b = writeBatch(db);
    b.set(doc(db, `conversations/${target}/messages/${mid}`), {
      senderId: user.uid, type: 'file', createdAt: serverTimestamp(),
      attachments: [{ storagePath: t.body.path, mime, size: bytes.length, name }],
    });
    b.update(doc(db, 'conversations', target), {
      lastActivityAt: serverTimestamp(),
      lastMessage: { id: mid, senderId: user.uid, type: 'file', preview: `📄 ${name}`, createdAt: serverTimestamp() },
    });
    b.update(doc(db, `conversations/${target}/members/${user.uid}`), { lastReadAt: serverTimestamp() });
    await b.commit();
    const n = await callFn(user, 'notify', { conversationId: target, messageId: mid });
    console.log('file sent', t.body.path, '; notify', n.status, JSON.stringify(n.body));
  });
} else if (cmd === 'fetch-file') {
  const [i, cid, out] = args;
  const bot = JSON.parse(readFileSync(FILE, 'utf8'))[Number(i)];
  await session(async (auth, db) => {
    const { user } = await signInWithEmailAndPassword(auth, bot.email, bot.password);
    const target = await resolveTarget(db, user.uid, cid);
    const q = query(collection(db, `conversations/${target}/messages`), orderBy('createdAt', 'desc'), limit(20));
    const m = (await getDocs(q)).docs.map((d) => d.data()).find((d) => d.type === 'file');
    if (!m) throw new Error('no file message');
    const a = m.attachments[0];
    const r = await callFn(user, 'media-url', { action: 'download', path: a.storagePath });
    if (r.status !== 200) throw new Error(`download url ${r.status}`);
    const got = Buffer.from(await (await fetch(r.body.url)).arrayBuffer());
    if (out) writeFileSync(out, got);
    console.log(JSON.stringify({ path: a.storagePath, name: a.name, mime: a.mime, size: a.size, downloaded: got.length }));
  });
} else if (cmd === 'send-location') {
  const [i, cid, lat, lng, accuracy] = args;
  const bot = JSON.parse(readFileSync(FILE, 'utf8'))[Number(i)];
  await session(async (auth, db) => {
    const { user } = await signInWithEmailAndPassword(auth, bot.email, bot.password);
    const target = await resolveTarget(db, user.uid, cid);
    const mid = randomBytes(16).toString('hex');
    const location = { lat: Number(lat), lng: Number(lng), ...(accuracy ? { accuracy: Number(accuracy) } : {}) };
    const b = writeBatch(db);
    b.set(doc(db, `conversations/${target}/messages/${mid}`), {
      senderId: user.uid, type: 'location', location, createdAt: serverTimestamp(),
    });
    b.update(doc(db, 'conversations', target), {
      lastActivityAt: serverTimestamp(),
      lastMessage: { id: mid, senderId: user.uid, type: 'location', preview: '📍 Location', createdAt: serverTimestamp() },
    });
    b.update(doc(db, `conversations/${target}/members/${user.uid}`), { lastReadAt: serverTimestamp() });
    await b.commit();
    const n = await callFn(user, 'notify', { conversationId: target, messageId: mid });
    console.log('location sent', JSON.stringify(location), '; notify', n.status, JSON.stringify(n.body));
  });
} else if (cmd === 'fetch-location') {
  const [i, cid] = args;
  const bot = JSON.parse(readFileSync(FILE, 'utf8'))[Number(i)];
  await session(async (auth, db) => {
    const { user } = await signInWithEmailAndPassword(auth, bot.email, bot.password);
    const target = await resolveTarget(db, user.uid, cid);
    const q = query(collection(db, `conversations/${target}/messages`), orderBy('createdAt', 'desc'), limit(20));
    const m = (await getDocs(q)).docs.map((d) => d.data()).find((d) => d.type === 'location');
    if (!m) throw new Error('no location message');
    console.log(JSON.stringify({ type: m.type, location: m.location, keys: Object.keys(m).sort().join(',') }));
  });
} else if (cmd === 'media') {
  // media <i> <download|delete> <path> -> what media-url answers this bot for one stored file
  const [i, action, path] = args;
  const bot = JSON.parse(readFileSync(FILE, 'utf8'))[Number(i)];
  await session(async (auth) => {
    const { user } = await signInWithEmailAndPassword(auth, bot.email, bot.password);
    const r = await callFn(user, 'media-url', { action, path });
    let fetched = null;
    if (r.status === 200 && r.body.url) fetched = (await fetch(r.body.url)).status;
    if (process.env.KEEP_URL && r.body.url) writeFileSync(process.env.KEEP_URL, r.body.url);
    console.log(JSON.stringify({ action, status: r.status, body: r.body.error ?? (r.body.url ? 'url' : r.body), fetched }));
  });
} else if (cmd === 'react') {
  // react <i> <cid> <emoji|-> -> sets (or with "-" removes) bot i's reaction on the newest message
  const [i, cid, emoji] = args;
  const bot = JSON.parse(readFileSync(FILE, 'utf8'))[Number(i)];
  await session(async (auth, db) => {
    const { user } = await signInWithEmailAndPassword(auth, bot.email, bot.password);
    const target = await resolveTarget(db, user.uid, cid);
    const q = query(collection(db, `conversations/${target}/messages`), orderBy('createdAt', 'desc'), limit(1));
    const m = (await getDocs(q)).docs[0];
    const { deleteField, updateDoc } = await import('firebase/firestore');
    try {
      await updateDoc(m.ref, { [`reactions.${user.uid}`]: emoji === '-' ? deleteField() : emoji });
      console.log(JSON.stringify({ reacted: emoji, message: m.id }));
    } catch (e) { console.log(JSON.stringify({ refused: e.code })); }
  });
} else if (cmd === 'last') {
  // last <i> <cid> -> the conversation summary and the newest message as this bot sees them
  const [i, cid] = args;
  const bot = JSON.parse(readFileSync(FILE, 'utf8'))[Number(i)];
  await session(async (auth, db) => {
    const { user } = await signInWithEmailAndPassword(auth, bot.email, bot.password);
    const target = await resolveTarget(db, user.uid, cid);
    const { getDoc } = await import('firebase/firestore');
    const c = (await getDoc(doc(db, 'conversations', target))).data();
    const q = query(collection(db, `conversations/${target}/messages`), orderBy('createdAt', 'desc'), limit(1));
    const m = (await getDocs(q)).docs[0]?.data();
    console.log(JSON.stringify({ preview: c.lastMessage?.preview, newest: m && { type: m.type, text: m.text ?? null, reactions: m.reactions ?? {}, edited: !!m.editedAt, deleted: m.deletedForEveryone ?? false, forwarded: m.forwarded ?? false, paths: (m.attachments ?? []).map((a) => a.storagePath), keys: Object.keys(m).sort().join(',') } }));
  });
} else if (cmd === 'pin') {
  // pin <i> <cid> <text> -> bot i pins the newest message with this text, as the app would
  const [i, cid, text] = args;
  const bot = JSON.parse(readFileSync(FILE, 'utf8'))[Number(i)];
  await session(async (auth, db) => {
    const { user } = await signInWithEmailAndPassword(auth, bot.email, bot.password);
    const target = await resolveTarget(db, user.uid, cid);
    const { getDoc, updateDoc } = await import('firebase/firestore');
    const before = (await getDoc(doc(db, 'conversations', target))).data().pinnedMessageIds ?? [];
    const q = query(collection(db, `conversations/${target}/messages`), orderBy('createdAt', 'desc'), limit(50));
    const m = (await getDocs(q)).docs.find((d) => d.data().text === text);
    if (!m) throw new Error('no such message');
    const after = [m.id, ...before.filter((x) => x !== m.id)].slice(0, 3);
    try {
      await updateDoc(doc(db, 'conversations', target), { pinnedMessageIds: after });
      console.log(JSON.stringify({ pinned: text, before: before.length, after: after.length }));
    } catch (e) { console.log(JSON.stringify({ refused: e.code, pins: before.length })); }
  });
} else if (cmd === 'group') {
  const [i, name, ...uids] = args;
  const bot = JSON.parse(readFileSync(FILE, 'utf8'))[Number(i)];
  await session(async (auth, db) => {
    const { user } = await signInWithEmailAndPassword(auth, bot.email, bot.password);
    const gid = `g_${randomBytes(10).toString('hex')}`;
    const conv = doc(db, 'conversations', gid);
    let b = writeBatch(db);
    b.set(conv, {
      type: 'group', name, ownerId: user.uid, memberIds: [user.uid], createdBy: user.uid,
      permissions: { send: 'all', addMembers: 'admins', editInfo: 'admins' },
      createdAt: serverTimestamp(), lastActivityAt: serverTimestamp(), typingKey: randomBytes(16).toString('hex'),
    });
    b.set(doc(db, `conversations/${gid}/members/${user.uid}`), { uid: user.uid, role: 'owner', joinedAt: serverTimestamp(), addedBy: user.uid });
    await b.commit();
    const { arrayUnion } = await import('firebase/firestore');
    for (const uid of uids) {
      b = writeBatch(db);
      b.update(conv, { memberIds: arrayUnion(uid), lastMembershipChange: { action: 'add', uid, by: user.uid, at: serverTimestamp() } });
      b.set(doc(db, `conversations/${gid}/members/${uid}`), { uid, role: 'member', joinedAt: serverTimestamp(), addedBy: user.uid });
      b.set(doc(collection(db, `conversations/${gid}/messages`)), { senderId: user.uid, type: 'system', event: { action: 'add', target: uid }, createdAt: serverTimestamp() });
      await b.commit();
    }
    console.log(JSON.stringify({ group: gid, added: uids.length }));
  });
} else if (cmd === 'group-event') {
  const [i, action, arg] = args;
  const bot = JSON.parse(readFileSync(FILE, 'utf8'))[Number(i)];
  await session(async (auth, db) => {
    const { user } = await signInWithEmailAndPassword(auth, bot.email, bot.password);
    const gid = await resolveTarget(db, user.uid, 'latest-group');
    const conv = doc(db, 'conversations', gid);
    const line = (event) => [doc(collection(db, `conversations/${gid}/messages`)),
      { senderId: user.uid, type: 'system', event, createdAt: serverTimestamp() }];
    const b = writeBatch(db);
    if (action === 'promote' || action === 'demote') {
      b.update(doc(db, `conversations/${gid}/members/${arg}`), { role: action === 'promote' ? 'admin' : 'member' });
      b.set(...line({ action, target: arg }));
    } else if (action === 'rename') {
      b.update(conv, { name: arg });
      b.set(...line({ action, name: arg }));
    } else if (action === 'leave') {
      const { arrayRemove } = await import('firebase/firestore');
      b.update(conv, { memberIds: arrayRemove(user.uid), lastMembershipChange: { action: 'remove', uid: user.uid, by: user.uid, at: serverTimestamp() } });
      b.delete(doc(db, `conversations/${gid}/members/${user.uid}`));
      b.set(...line({ action: 'remove', target: user.uid }));
    } else if (action === 'fake') {
      b.set(...line({ action: 'add', target: arg }));
    }
    try { await b.commit(); console.log(JSON.stringify({ ok: action })); }
    catch (e) { console.log(JSON.stringify({ refused: action, code: e.code })); }
  });
} else if (cmd === 'forward-files') {
  // forward-files <i> <fromCid> <fromMid> <toCid> -> what media-url answers when bot i asks to copy
  const [i, fromCid, fromMid, toCid] = args;
  const bot = JSON.parse(readFileSync(FILE, 'utf8'))[Number(i)];
  await session(async (auth, db) => {
    const { user } = await signInWithEmailAndPassword(auth, bot.email, bot.password);
    const from = await resolveTarget(db, user.uid, fromCid).catch(() => fromCid);
    const to = await resolveTarget(db, user.uid, toCid).catch(() => toCid);
    const r = await callFn(user, 'media-url', {
      action: 'forward',
      from: { conversationId: from, messageId: fromMid },
      to: { conversationId: to, messageId: randomBytes(16).toString('hex') },
    });
    console.log(JSON.stringify({ status: r.status, body: r.body }));
  });
} else if (cmd === 'online') {
  const [i, seconds] = args;
  await asBot(i, async (user, _db, rtdb) => {
    const s = dbRef(rtdb, `status/${user.uid}/sessions/bot`);
    await dbSet(s, { connectedAt: dbNow(), platform: 'node' });
    console.log('online');
    await sleep(Number(seconds) * 1000);
    await dbRemove(s);
    await dbSet(dbRef(rtdb, `lastSeen/${user.uid}`), dbNow());
    console.log('offline; last seen', (await dbGet(dbRef(rtdb, `lastSeen/${user.uid}`))).val());
  });
} else if (cmd === 'type') {
  const [i, cid, seconds] = args;
  await asBot(i, async (user, db, rtdb) => {
    const target = await resolveTarget(db, user.uid, cid);
    const { getDoc } = await import('firebase/firestore');
    const key = (await getDoc(doc(db, 'conversations', target))).data().typingKey;
    const t = dbRef(rtdb, `typing/${key}/${user.uid}`);
    const end = Date.now() + Number(seconds) * 1000;
    while (Date.now() < end) {
      await dbSet(t, dbNow());
      await sleep(3000);
    }
    await dbRemove(t);
    console.log('stopped typing');
  });
} else if (cmd === 'privacy') {
  const [i, field, value] = args;
  await asBot(i, async (user, _db, rtdb) => {
    const p = dbRef(rtdb, `privacy/${user.uid}`);
    const cur = (await dbGet(p)).val() ?? { online: 'everyone', lastSeen: 'everyone' };
    await dbSet(p, { ...cur, [field]: value });
    console.log('privacy', JSON.stringify({ ...cur, [field]: value }));
  });
} else if (cmd === 'block' || cmd === 'unblock') {
  const [i, cid] = args;
  await asBot(i, async (user, db, rtdb) => {
    const { getDoc, setDoc, deleteDoc } = await import('firebase/firestore');
    const target = await resolveTarget(db, user.uid, cid);
    const c = (await getDoc(doc(db, 'conversations', target))).data();
    const other = c.memberIds.find((m) => m !== user.uid);
    const ref = doc(db, 'blocks', `${user.uid}_${other}`);
    // Same two writes as the app: Firestore block, then the RTDB mirror that hides presence.
    if (cmd === 'block') {
      await setDoc(ref, { blocker: user.uid, blocked: other, createdAt: serverTimestamp() });
      await dbSet(dbRef(rtdb, `blocks/${user.uid}/${other}`), true);
    } else {
      await deleteDoc(ref);
      await dbRemove(dbRef(rtdb, `blocks/${user.uid}/${other}`));
    }
    console.log(cmd === 'block' ? 'blocked' : 'unblocked', other);
  });
} else if (cmd === 'peek') {
  const [i, cid] = args;
  await asBot(i, async (user, db, rtdb) => {
    const target = await resolveTarget(db, user.uid, cid);
    const { getDoc } = await import('firebase/firestore');
    const c = (await getDoc(doc(db, 'conversations', target))).data();
    const other = c.memberIds.find((m) => m !== user.uid);
    const read = async (path) => {
      try { return (await dbGet(dbRef(rtdb, path))).val(); } catch (e) { return `denied (${e.message.slice(0, 40)})`; }
    };
    console.log(JSON.stringify({
      conversation: target, typingKeyLength: c.typingKey?.length ?? 0,
      typing: await read(`typing/${c.typingKey}`),
      otherSessions: await read(`status/${other}/sessions`),
      otherLastSeen: await read(`lastSeen/${other}`),
    }, null, 1));
  });
} else if (cmd === 'profile-photo') {
  const [i, file] = args;
  await asBot(i, async (user, db) => {
    let path = null;
    if (file !== '-') {
      const bytes = readFileSync(file);
      const t = await callFn(user, 'media-url', {
        action: 'profile-photo', contentType: 'image/jpeg', size: bytes.length,
      });
      if (t.status !== 200) throw new Error(`upload url ${t.status}`);
      const up = await fetch(t.body.uploadUrl, {
        method: 'PUT', headers: { 'content-type': 'image/jpeg' }, body: bytes,
      });
      if (!up.ok) throw new Error(`upload ${up.status}`);
      path = t.body.path;
    }
    await updateDoc(doc(db, 'profiles', user.uid), {
      photoPath: path ?? deleteField(), updatedAt: serverTimestamp(),
    });
    const c = await callFn(user, 'media-url', { action: 'profile-photo-cleanup' });
    console.log(JSON.stringify({ photoPath: path, cleanup: c.body }));
  });
} else if (cmd === 'photo-of') {
  const [i, uid] = args;
  await asBot(i, async (user, db) => {
    const path = (await getDoc(doc(db, 'profiles', uid))).data()?.photoPath ?? null;
    if (!path) return console.log(JSON.stringify({ photoPath: null }));
    const r = await callFn(user, 'media-url', { action: 'download', path });
    const fetched = r.status === 200 ? (await fetch(r.body.url)).status : null;
    console.log(JSON.stringify({ photoPath: path, status: r.status, error: r.body.error, fetched }));
  });
} else if (cmd === 'invite') {
  const [i, mode] = args;
  await asBot(i, async (user, db) => {
    const cid = await resolveTarget(db, user.uid, 'latest-group');
    const previous = (await getDoc(doc(db, 'conversations', cid))).data()?.inviteCode ?? null;
    const abc = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';
    const code = mode === 'off' ? null : [...randomBytes(22)].map((b) => abc[b % 62]).join('');
    const b = writeBatch(db);
    if (previous) b.delete(doc(db, 'invites', previous));
    if (code) b.set(doc(db, 'invites', code), { cid, createdBy: user.uid, createdAt: serverTimestamp() });
    b.update(doc(db, 'conversations', cid), { inviteCode: code ?? deleteField() });
    await b.commit();
    console.log(JSON.stringify({ cid, code, previous }));
  });
} else if (cmd === 'invite-preview') {
  const [i, code] = args;
  await asBot(i, async (user) => {
    const r = await callFn(user, 'invite-preview', { code });
    console.log(JSON.stringify({ status: r.status, body: r.body }));
  });
} else if (cmd === 'join') {
  const [i, code] = args;
  await asBot(i, async (user, db) => {
    let cid;
    try {
      cid = (await getDoc(doc(db, 'invites', code))).data()?.cid;
    } catch (e) {
      return console.log('invite read refused:', e.code);
    }
    if (!cid) return console.log('no such invite');
    const r = await callFn(user, 'invite-preview', { code });
    // A non-member cannot read the group; the join batch appends via arrayUnion like the app.
    const { arrayUnion } = await import('firebase/firestore');
    const b = writeBatch(db);
    b.update(doc(db, 'conversations', cid), {
      memberIds: arrayUnion(user.uid),
      lastMembershipChange: { action: 'join', uid: user.uid, by: user.uid, at: serverTimestamp(), code },
    });
    b.set(doc(db, `conversations/${cid}/members/${user.uid}`), {
      uid: user.uid, role: 'member', joinedAt: serverTimestamp(), addedBy: user.uid,
    });
    b.set(doc(collection(db, `conversations/${cid}/messages`)), {
      senderId: user.uid, type: 'system', event: { action: 'join' }, createdAt: serverTimestamp(),
    });
    try {
      await b.commit();
      console.log('joined', cid, 'preview', r.status);
    } catch (e) {
      console.log('join rejected:', e.code, 'preview', r.status);
    }
  });
} else if (cmd === 'bio') {
  const [i, text] = args;
  await asBot(i, async (user, db) => {
    await updateDoc(doc(db, 'profiles', user.uid), {
      bio: text === '-' ? deleteField() : text, updatedAt: serverTimestamp(),
    });
    console.log('bio set');
  });
} else if (cmd === 'profile-of') {
  const [i, uid] = args;
  await asBot(i, async (user, db) => {
    const p = (await getDoc(doc(db, 'profiles', uid))).data();
    console.log(JSON.stringify({ displayName: p?.displayName, searchName: p?.searchName, bio: p?.bio ?? null }));
  });
} else if (cmd === 'receipt') {
  const [i, cid, kind] = args;
  const bot = JSON.parse(readFileSync(FILE, 'utf8'))[Number(i)];
  await session(async (auth, db) => {
    const { user } = await signInWithEmailAndPassword(auth, bot.email, bot.password);
    const target = await resolveTarget(db, user.uid, cid);
    await updateDoc(doc(db, `conversations/${target}/members/${user.uid}`),
      kind === 'read' ? { lastReadAt: serverTimestamp(), markedUnread: false } : { lastDeliveredAt: serverTimestamp() });
    console.log(kind, 'stamped in', target);
  });
} else if (cmd === 'receipts') {
  const [i, cid] = args;
  const bot = JSON.parse(readFileSync(FILE, 'utf8'))[Number(i)];
  await session(async (auth, db) => {
    const { user } = await signInWithEmailAndPassword(auth, bot.email, bot.password);
    const target = await resolveTarget(db, user.uid, cid);
    const ms = await getDocs(collection(db, `conversations/${target}/members`));
    const iso = (t) => t?.toDate().toISOString() ?? null;
    console.log(JSON.stringify(ms.docs.map((d) => ({ uid: d.id, delivered: iso(d.data().lastDeliveredAt), read: iso(d.data().lastReadAt) }))));
  });
} else if (cmd === 'cleanup') {
  if (!existsSync(FILE)) process.exit(0);
  for (const bot of JSON.parse(readFileSync(FILE, 'utf8'))) {
    await session(async (auth, db) => {
      const { user } = await signInWithEmailAndPassword(auth, bot.email, bot.password);
      const rtdb = getDatabase(auth.app);
      await dbRemove(dbRef(rtdb, `privacy/${user.uid}`)).catch(() => {});
      await dbRemove(dbRef(rtdb, `lastSeen/${user.uid}`)).catch(() => {});
      // Rules allow writes per entry only, so clear the mirror one child at a time.
      const mirror = (await dbGet(dbRef(rtdb, `blocks/${user.uid}`)).catch(() => null))?.val() ?? {};
      for (const other of Object.keys(mirror)) await dbRemove(dbRef(rtdb, `blocks/${user.uid}/${other}`));
      goOffline(rtdb);
      for (const b of (await getDocs(query(collection(db, 'blocks'), where('blocker', '==', user.uid)))).docs) {
        await deleteDoc(b.ref);
      }
      await deleteDoc(doc(db, 'usernames', bot.username)).catch(() => {});
      // Without this the profile outlives the account and keeps showing up in search.
      await deleteDoc(doc(db, 'profiles', user.uid)).catch((e) => console.error('profile left:', e.code));
      await deleteUser(user);
      console.log('deleted', bot.displayName);
    });
  }
  rmSync(FILE);
} else {
  console.error('usage: node bots.e2e.mjs create | send <i> <cid> <text> | cleanup');
  process.exit(2);
}

process.exit(0);
