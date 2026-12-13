// Firestore security rules tests. Run with `npm test` (starts the emulator).
import { after, before, beforeEach, describe, it } from 'node:test';
import { readFileSync } from 'node:fs';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  doc,
  getDoc,
  serverTimestamp,
  setDoc,
  updateDoc,
  writeBatch,
  Timestamp,
} from 'firebase/firestore';

const ALICE = 'alice';
const BOB = 'bob';
const EVE = 'eve';
const CID = `d_${ALICE}_${BOB}`;

let env;

const db = (uid) => env.authenticatedContext(uid).firestore();
const anon = () => env.unauthenticatedContext().firestore();

async function seed(fn) {
  await env.withSecurityRulesDisabled(async (ctx) => fn(ctx.firestore()));
}

async function seedDirectChat() {
  await seed(async (f) => {
    await setDoc(doc(f, 'conversations', CID), {
      type: 'direct',
      directKey: `${ALICE}_${BOB}`,
      memberIds: [ALICE, BOB],
      createdBy: ALICE,
      createdAt: Timestamp.now(),
    });
    await setDoc(doc(f, `conversations/${CID}/members/${ALICE}`), { role: 'member' });
    await setDoc(doc(f, `conversations/${CID}/members/${BOB}`), { role: 'member' });
  });
}

function textMessage(senderId, text = 'hello') {
  return { senderId, type: 'text', text, createdAt: serverTimestamp() };
}

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-chat',
    firestore: { rules: readFileSync('../../firestore.rules', 'utf8') },
  });
});

after(async () => env.cleanup());
beforeEach(async () => env.clearFirestore());

describe('direct conversation creation', () => {
  it('lets a user create a direct chat with deterministic id and both member docs', async () => {
    const f = db(ALICE);
    const batch = writeBatch(f);
    batch.set(doc(f, 'conversations', CID), {
      type: 'direct',
      directKey: `${ALICE}_${BOB}`,
      memberIds: [ALICE, BOB],
      createdBy: ALICE,
      createdAt: serverTimestamp(),
    });
    batch.set(doc(f, `conversations/${CID}/members/${ALICE}`), { role: 'member', joinedAt: serverTimestamp() });
    batch.set(doc(f, `conversations/${CID}/members/${BOB}`), { role: 'member', joinedAt: serverTimestamp() });
    await assertSucceeds(batch.commit());
  });

  it('rejects a non-deterministic conversation id (prevents duplicate chats)', async () => {
    await assertFails(setDoc(doc(db(ALICE), 'conversations', 'random-id'), {
      type: 'direct',
      directKey: `${ALICE}_${BOB}`,
      memberIds: [ALICE, BOB],
      createdBy: ALICE,
      createdAt: serverTimestamp(),
    }));
  });

  it('rejects creating a chat between two other users', async () => {
    await assertFails(setDoc(doc(db(EVE), 'conversations', CID), {
      type: 'direct',
      directKey: `${ALICE}_${BOB}`,
      memberIds: [ALICE, BOB],
      createdBy: EVE,
      createdAt: serverTimestamp(),
    }));
  });

  it('rejects client-created groups (groups go through a callable)', async () => {
    await assertFails(setDoc(doc(db(ALICE), 'conversations', 'g1'), {
      type: 'group',
      memberIds: [ALICE, BOB],
      createdBy: ALICE,
      createdAt: serverTimestamp(),
    }));
  });

  it('rejects creation when one user blocked the other', async () => {
    await seed((f) => setDoc(doc(f, 'blocks', `${ALICE}_${BOB}`), { blockedBy: [BOB] }));
    await assertFails(setDoc(doc(db(ALICE), 'conversations', CID), {
      type: 'direct',
      directKey: `${ALICE}_${BOB}`,
      memberIds: [ALICE, BOB],
      createdBy: ALICE,
      createdAt: serverTimestamp(),
    }));
  });
});

describe('conversation and message access', () => {
  beforeEach(seedDirectChat);

  it('members can read the conversation; outsiders and anonymous cannot', async () => {
    await assertSucceeds(getDoc(doc(db(BOB), 'conversations', CID)));
    await assertFails(getDoc(doc(db(EVE), 'conversations', CID)));
    await assertFails(getDoc(doc(anon(), 'conversations', CID)));
  });

  it('a member can send a message as themself', async () => {
    await assertSucceeds(setDoc(doc(db(ALICE), `conversations/${CID}/messages/m1`), textMessage(ALICE)));
  });

  it('a member cannot spoof another sender', async () => {
    await assertFails(setDoc(doc(db(ALICE), `conversations/${CID}/messages/m1`), textMessage(BOB)));
  });

  it('a non-member cannot send or read messages', async () => {
    await assertFails(setDoc(doc(db(EVE), `conversations/${CID}/messages/m1`), textMessage(EVE)));
    await seed((f) => setDoc(doc(f, `conversations/${CID}/messages/m1`), { ...textMessage(ALICE), createdAt: Timestamp.now() }));
    await assertFails(getDoc(doc(db(EVE), `conversations/${CID}/messages/m1`)));
  });

  it('rejects client-supplied timestamps (server time only)', async () => {
    await assertFails(setDoc(doc(db(ALICE), `conversations/${CID}/messages/m1`), {
      ...textMessage(ALICE),
      createdAt: Timestamp.fromDate(new Date('2030-01-01')),
    }));
  });

  it('rejects oversized text and unknown fields', async () => {
    await assertFails(setDoc(doc(db(ALICE), `conversations/${CID}/messages/m1`), textMessage(ALICE, 'x'.repeat(4001))));
    await assertFails(setDoc(doc(db(ALICE), `conversations/${CID}/messages/m2`), { ...textMessage(ALICE), reactionCounts: { '👍': 99 } }));
  });

  it('blocks sending in a direct chat after a block', async () => {
    await seed((f) => setDoc(doc(f, 'blocks', `${ALICE}_${BOB}`), { blockedBy: [BOB] }));
    await assertFails(setDoc(doc(db(ALICE), `conversations/${CID}/messages/m1`), textMessage(ALICE)));
  });
});

describe('editing and deleting messages', () => {
  beforeEach(async () => {
    await seedDirectChat();
    await seed((f) => setDoc(doc(f, `conversations/${CID}/messages/m1`), {
      senderId: ALICE, type: 'text', text: 'hello', createdAt: Timestamp.now(),
    }));
  });

  it('the sender can edit text within the window', async () => {
    await assertSucceeds(updateDoc(doc(db(ALICE), `conversations/${CID}/messages/m1`), { text: 'hi', editedAt: serverTimestamp() }));
  });

  it('another member cannot edit or delete the message', async () => {
    await assertFails(updateDoc(doc(db(BOB), `conversations/${CID}/messages/m1`), { text: 'hacked', editedAt: serverTimestamp() }));
    await assertFails(updateDoc(doc(db(BOB), `conversations/${CID}/messages/m1`), { deletedForEveryone: true }));
  });

  it('the sender cannot edit after the 15 minute window', async () => {
    await seed((f) => setDoc(doc(f, `conversations/${CID}/messages/old`), {
      senderId: ALICE, type: 'text', text: 'old', createdAt: Timestamp.fromMillis(Date.now() - 16 * 60 * 1000),
    }));
    await assertFails(updateDoc(doc(db(ALICE), `conversations/${CID}/messages/old`), { text: 'new', editedAt: serverTimestamp() }));
  });

  it('the sender can delete for everyone; the sender cannot change senderId', async () => {
    await assertSucceeds(updateDoc(doc(db(ALICE), `conversations/${CID}/messages/m1`), { deletedForEveryone: true }));
    await seed((f) => setDoc(doc(f, `conversations/${CID}/messages/m2`), {
      senderId: ALICE, type: 'text', text: 'x', createdAt: Timestamp.now(),
    }));
    await assertFails(updateDoc(doc(db(ALICE), `conversations/${CID}/messages/m2`), { senderId: BOB }));
  });
});

describe('member state and roles', () => {
  beforeEach(seedDirectChat);

  it('a member can update their own read watermark and list state', async () => {
    await assertSucceeds(updateDoc(doc(db(ALICE), `conversations/${CID}/members/${ALICE}`), {
      lastReadAt: serverTimestamp(), pinned: true,
    }));
  });

  it('a member cannot change their role or another member\'s state', async () => {
    await assertFails(updateDoc(doc(db(ALICE), `conversations/${CID}/members/${ALICE}`), { role: 'owner' }));
    await assertFails(updateDoc(doc(db(ALICE), `conversations/${CID}/members/${BOB}`), { archived: true }));
  });

  it('clients cannot write unread counters', async () => {
    await assertFails(updateDoc(doc(db(ALICE), `conversations/${CID}/members/${ALICE}`), { unreadCount: 0 }));
  });
});

describe('reactions', () => {
  beforeEach(async () => {
    await seedDirectChat();
    await seed((f) => setDoc(doc(f, `conversations/${CID}/messages/m1`), {
      senderId: ALICE, type: 'text', text: 'hello', createdAt: Timestamp.now(),
    }));
  });

  it('a member reacts under their own uid only', async () => {
    await assertSucceeds(setDoc(doc(db(BOB), `conversations/${CID}/messages/m1/reactions/${BOB}`), { emoji: '❤️', updatedAt: serverTimestamp() }));
    await assertFails(setDoc(doc(db(BOB), `conversations/${CID}/messages/m1/reactions/${ALICE}`), { emoji: '❤️', updatedAt: serverTimestamp() }));
    await assertFails(setDoc(doc(db(EVE), `conversations/${CID}/messages/m1/reactions/${EVE}`), { emoji: '❤️', updatedAt: serverTimestamp() }));
  });
});

describe('users, profiles and usernames', () => {
  it('private user docs are readable only by the owner', async () => {
    await seed((f) => setDoc(doc(f, 'users', ALICE), { email: 'a@example.com' }));
    await assertSucceeds(getDoc(doc(db(ALICE), 'users', ALICE)));
    await assertFails(getDoc(doc(db(BOB), 'users', ALICE)));
  });

  it('device tokens are private to their owner', async () => {
    await seed((f) => setDoc(doc(f, `users/${ALICE}/devices/d1`), { fcmToken: 't' }));
    await assertFails(getDoc(doc(db(BOB), `users/${ALICE}/devices/d1`)));
  });

  it('a username can be claimed once, and only for yourself', async () => {
    await assertSucceeds(setDoc(doc(db(ALICE), 'usernames', 'alice_1'), { uid: ALICE }));
    await assertFails(setDoc(doc(db(BOB), 'usernames', 'alice_1'), { uid: BOB }));
    await assertFails(setDoc(doc(db(BOB), 'usernames', 'bob_x'), { uid: ALICE }));
    await assertFails(setDoc(doc(db(BOB), 'usernames', 'Bad Name'), { uid: BOB }));
  });

  it('a profile must reference the caller\'s own username claim', async () => {
    await seed((f) => setDoc(doc(f, 'usernames', 'alice_1'), { uid: ALICE }));
    const profile = (username) => ({
      displayName: 'Alice', username, usernameLower: username.toLowerCase(),
      searchName: 'alice', updatedAt: serverTimestamp(),
    });
    await assertSucceeds(setDoc(doc(db(ALICE), 'profiles', ALICE), profile('alice_1')));
    await assertFails(setDoc(doc(db(BOB), 'profiles', BOB), profile('alice_1')));
  });
});

describe('reports', () => {
  it('a user can file a report but nobody can read reports from the client', async () => {
    await assertSucceeds(setDoc(doc(db(ALICE), 'reports', 'r1'), {
      reporterId: ALICE, targetUid: EVE, reason: 'spam', createdAt: serverTimestamp(),
    }));
    await assertFails(getDoc(doc(db(ALICE), 'reports', 'r1')));
    await assertFails(setDoc(doc(db(ALICE), 'reports', 'r2'), {
      reporterId: BOB, targetUid: EVE, reason: 'spam', createdAt: serverTimestamp(),
    }));
  });
});
