// Throwaway bot users for manual app checks against the dev project.
//   node bots.e2e.mjs create            -> two bots with profiles (saved to .e2e-bots.json, git-ignored)
//   node bots.e2e.mjs send <i> <cid> <text> -> bot i sends a message to conversation cid, then notify
//   node bots.e2e.mjs cleanup           -> releases usernames and deletes the bot accounts
import { existsSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { randomBytes } from 'node:crypto';
import { deleteApp, initializeApp } from 'firebase/app';
import {
  createUserWithEmailAndPassword, deleteUser, getAuth, signInWithEmailAndPassword,
} from 'firebase/auth';
import {
  collection, deleteDoc, doc, getDocs, getFirestore, limit, orderBy, query, serverTimestamp, where, writeBatch,
} from 'firebase/firestore';

const FILE = new URL('./.e2e-bots.json', import.meta.url);
const options = readFileSync(new URL('../../lib/firebase_options_dev.dart', import.meta.url), 'utf8');
const android = options.slice(options.indexOf('static const FirebaseOptions android'));
const pick = (k) => android.match(new RegExp(`${k}: '([^']+)'`))[1];
const config = { apiKey: pick('apiKey'), projectId: pick('projectId'), appId: pick('appId') };

async function session(fn) {
  const app = initializeApp(config, `bots-${randomBytes(3).toString('hex')}`);
  try {
    return await fn(getAuth(app), getFirestore(app));
  } finally {
    await deleteApp(app);
  }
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
    let target = cid;
    if (cid === 'latest-group') {
      const q = query(collection(db, 'conversations'), where('memberIds', 'array-contains', user.uid),
        orderBy('lastActivityAt', 'desc'), limit(10));
      const groups = (await getDocs(q)).docs.filter((d) => d.data().type === 'group');
      if (!groups.length) throw new Error('bot is in no group');
      target = groups[0].id;
    }
    const mid = randomBytes(16).toString('hex');
    const b = writeBatch(db);
    b.set(doc(db, `conversations/${target}/messages/${mid}`), {
      senderId: user.uid, type: 'text', text, createdAt: serverTimestamp(),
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
} else if (cmd === 'cleanup') {
  if (!existsSync(FILE)) process.exit(0);
  for (const bot of JSON.parse(readFileSync(FILE, 'utf8'))) {
    await session(async (auth, db) => {
      const { user } = await signInWithEmailAndPassword(auth, bot.email, bot.password);
      await deleteDoc(doc(db, 'usernames', bot.username)).catch(() => {});
      await deleteUser(user);
      console.log('deleted', bot.displayName);
    });
  }
  rmSync(FILE);
} else {
  console.error('usage: node bots.e2e.mjs create | send <i> <cid> <text> | cleanup');
  process.exit(2);
}
