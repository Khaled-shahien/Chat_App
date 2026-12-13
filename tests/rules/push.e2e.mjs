// Live push check: a throwaway user ("bot") messages the user who owns <username> and asks
// the notify Edge Function to push it. Run while that user's app is open on a device.
//   node push.e2e.mjs <username> [text]
// Prints the notify result ({ sent, skipped }) and deletes the bot user afterwards.
import { readFileSync } from 'node:fs';
import { randomBytes } from 'node:crypto';
import { deleteApp, initializeApp } from 'firebase/app';
import { createUserWithEmailAndPassword, deleteUser, getAuth } from 'firebase/auth';
import { doc, getDoc, getFirestore, serverTimestamp, writeBatch } from 'firebase/firestore';

const [username, text = 'Hello from the push test 👋'] = process.argv.slice(2);
if (!username) {
  console.error('usage: node push.e2e.mjs <username> [text]');
  process.exit(2);
}

const options = readFileSync('../../lib/firebase_options_dev.dart', 'utf8');
const android = options.slice(options.indexOf('static const FirebaseOptions android'));
const pick = (k) => android.match(new RegExp(`${k}: '([^']+)'`))[1];
const app = initializeApp({ apiKey: pick('apiKey'), projectId: pick('projectId'), appId: pick('appId') }, 'push-e2e');
const auth = getAuth(app);
const db = getFirestore(app);

const { user } = await createUserWithEmailAndPassword(
  auth,
  `e2e-bot-${randomBytes(4).toString('hex')}@example.test`,
  randomBytes(18).toString('base64url'),
);
try {
  const me = user.uid;
  const botName = `bot_${randomBytes(3).toString('hex')}`;
  const setup = writeBatch(db);
  setup.set(doc(db, 'usernames', botName), { uid: me });
  setup.set(doc(db, 'profiles', me), {
    displayName: 'Push Test Bot', username: botName, usernameLower: botName,
    searchName: 'push test bot', updatedAt: serverTimestamp(),
  });
  await setup.commit();

  const claim = await getDoc(doc(db, 'usernames', username.toLowerCase()));
  if (!claim.exists()) throw new Error(`no user @${username}`);
  const other = claim.data().uid;
  const pair = [me, other].sort();
  const cid = `d_${pair[0]}_${pair[1]}`;

  const create = writeBatch(db);
  create.set(doc(db, 'conversations', cid), {
    type: 'direct', directKey: `${pair[0]}_${pair[1]}`, memberIds: pair, createdBy: me,
    createdAt: serverTimestamp(), lastActivityAt: serverTimestamp(),
    typingKey: randomBytes(24).toString('base64url'),
  });
  for (const m of pair) {
    create.set(doc(db, `conversations/${cid}/members/${m}`), {
      uid: m, role: 'member', joinedAt: serverTimestamp(), addedBy: me,
    });
  }
  await create.commit();

  const mid = randomBytes(16).toString('hex');
  const send = writeBatch(db);
  send.set(doc(db, `conversations/${cid}/messages/${mid}`), {
    senderId: me, type: 'text', text, createdAt: serverTimestamp(),
  });
  send.update(doc(db, 'conversations', cid), {
    lastActivityAt: serverTimestamp(),
    lastMessage: { id: mid, senderId: me, type: 'text', preview: text.slice(0, 120), createdAt: serverTimestamp() },
  });
  await send.commit();

  const res = await fetch('https://rgsqetlqpqfcnjpjiqzm.supabase.co/functions/v1/notify', {
    method: 'POST',
    headers: { authorization: `Bearer ${await user.getIdToken()}`, 'content-type': 'application/json' },
    body: JSON.stringify({ conversationId: cid, messageId: mid }),
  });
  console.log('notify', res.status, await res.text(), 'conversation', cid);
} finally {
  await deleteUser(user).catch(() => {});
  await deleteApp(app);
}
