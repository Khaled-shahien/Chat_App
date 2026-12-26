// Firestore security rules tests (free-tier model: no Cloud Functions, rules are the only
// server-side enforcement). Run with `npm test` (starts the emulator).
import { after, before, beforeEach, describe, it } from 'node:test';
import { readFileSync } from 'node:fs';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  arrayRemove,
  arrayUnion,
  collection,
  deleteField,
  collectionGroup,
  deleteDoc,
  doc,
  getDoc,
  getDocs,
  query,
  serverTimestamp,
  setDoc,
  Timestamp,
  updateDoc,
  where,
  writeBatch,
} from 'firebase/firestore';

const ALICE = 'alice';
const BOB = 'bob';
const CAROL = 'carol';
const EVE = 'eve';
const CID = `d_${ALICE}_${BOB}`;
const GID = 'g1';
const TYPING_KEY = 'tk_0123456789abcdefghijkl';

let env;

const db = (uid) => env.authenticatedContext(uid).firestore();
const anon = () => env.unauthenticatedContext().firestore();

async function seed(fn) {
  await env.withSecurityRulesDisabled(async (ctx) => fn(ctx.firestore()));
}

// ---------- fixtures ----------

function directBatch(f, creator = ALICE) {
  const batch = writeBatch(f);
  batch.set(doc(f, 'conversations', CID), {
    type: 'direct',
    directKey: `${ALICE}_${BOB}`,
    memberIds: [ALICE, BOB],
    createdBy: creator,
    createdAt: serverTimestamp(),
    lastActivityAt: serverTimestamp(),
    typingKey: TYPING_KEY,
  });
  for (const m of [ALICE, BOB]) {
    batch.set(doc(f, `conversations/${CID}/members/${m}`), {
      uid: m, role: 'member', joinedAt: serverTimestamp(), addedBy: creator,
    });
  }
  return batch;
}

async function seedDirectChat() {
  await seed(async (f) => {
    await setDoc(doc(f, 'conversations', CID), {
      type: 'direct', directKey: `${ALICE}_${BOB}`, memberIds: [ALICE, BOB],
      createdBy: ALICE, createdAt: Timestamp.now(), lastActivityAt: Timestamp.now(), typingKey: TYPING_KEY,
    });
    for (const m of [ALICE, BOB]) {
      await setDoc(doc(f, `conversations/${CID}/members/${m}`), { uid: m, role: 'member' });
    }
  });
}

// Group owned by ALICE with BOB as member and CAROL as admin. `send` is admins-only.
async function seedGroup({ send = 'all', addMembers = 'admins', editInfo = 'admins' } = {}) {
  await seed(async (f) => {
    await setDoc(doc(f, 'conversations', GID), {
      type: 'group', name: 'Team', ownerId: ALICE, memberIds: [ALICE, BOB, CAROL],
      permissions: { send, addMembers, editInfo },
      createdBy: ALICE, createdAt: Timestamp.now(), lastActivityAt: Timestamp.now(), typingKey: TYPING_KEY,
    });
    await setDoc(doc(f, `conversations/${GID}/members/${ALICE}`), { uid: ALICE, role: 'owner' });
    await setDoc(doc(f, `conversations/${GID}/members/${BOB}`), { uid: BOB, role: 'member' });
    await setDoc(doc(f, `conversations/${GID}/members/${CAROL}`), { uid: CAROL, role: 'admin' });
  });
}

function textMessage(senderId, text = 'hello') {
  return { senderId, type: 'text', text, createdAt: serverTimestamp() };
}

function addMemberBatch(f, by, newId, cid = GID, members = [ALICE, BOB, CAROL]) {
  const batch = writeBatch(f);
  batch.update(doc(f, 'conversations', cid), {
    memberIds: [...members, newId],
    lastMembershipChange: { action: 'add', uid: newId, by, at: serverTimestamp() },
  });
  batch.set(doc(f, `conversations/${cid}/members/${newId}`), {
    uid: newId, role: 'member', joinedAt: serverTimestamp(), addedBy: by,
  });
  return batch;
}

function removeMemberBatch(f, by, goneId, members = [ALICE, BOB, CAROL]) {
  const batch = writeBatch(f);
  batch.update(doc(f, 'conversations', GID), {
    memberIds: members.filter((m) => m !== goneId),
    lastMembershipChange: { action: 'remove', uid: goneId, by, at: serverTimestamp() },
  });
  batch.delete(doc(f, `conversations/${GID}/members/${goneId}`));
  return batch;
}

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-chat',
    firestore: { rules: readFileSync('../../firestore.rules', 'utf8') },
  });
});

after(async () => env.cleanup());
beforeEach(async () => env.clearFirestore());

// ---------- direct conversations ----------

describe('direct conversation creation', () => {
  it('creates a direct chat with deterministic id and both member docs in one batch', async () => {
    await assertSucceeds(directBatch(db(ALICE)).commit());
  });

  it('rejects the conversation without its member docs', async () => {
    const f = db(ALICE);
    await assertFails(setDoc(doc(f, 'conversations', CID), {
      type: 'direct', directKey: `${ALICE}_${BOB}`, memberIds: [ALICE, BOB], createdBy: ALICE,
      createdAt: serverTimestamp(), lastActivityAt: serverTimestamp(), typingKey: TYPING_KEY,
    }));
  });

  it('rejects a non-deterministic id (prevents duplicate chats)', async () => {
    const f = db(ALICE);
    const batch = writeBatch(f);
    batch.set(doc(f, 'conversations', 'random'), {
      type: 'direct', directKey: `${ALICE}_${BOB}`, memberIds: [ALICE, BOB], createdBy: ALICE,
      createdAt: serverTimestamp(), lastActivityAt: serverTimestamp(), typingKey: TYPING_KEY,
    });
    await assertFails(batch.commit());
  });

  it('rejects a second creation of the same chat', async () => {
    await seedDirectChat();
    await assertFails(directBatch(db(BOB), BOB).commit());
  });

  it('rejects creating a chat between two other users', async () => {
    await assertFails(directBatch(db(EVE), EVE).commit());
  });

  it('rejects creation when either user blocked the other', async () => {
    await seed((f) => setDoc(doc(f, 'blocks', `${BOB}_${ALICE}`), { blocker: BOB, blocked: ALICE }));
    await assertFails(directBatch(db(ALICE)).commit());
  });
});

describe('conversation and message access', () => {
  beforeEach(seedDirectChat);

  it('members can read; outsiders and anonymous cannot', async () => {
    await assertSucceeds(getDoc(doc(db(BOB), 'conversations', CID)));
    await assertFails(getDoc(doc(db(EVE), 'conversations', CID)));
    await assertFails(getDoc(doc(anon(), 'conversations', CID)));
  });

  it('the conversation list query is allowed only for your own uid', async () => {
    await assertSucceeds(getDocs(query(collection(db(ALICE), 'conversations'), where('memberIds', 'array-contains', ALICE))));
    await assertFails(getDocs(query(collection(db(EVE), 'conversations'), where('memberIds', 'array-contains', ALICE))));
    await assertFails(getDocs(collection(db(ALICE), 'conversations')));
  });

  it('personal member state is queryable across conversations only for yourself', async () => {
    await assertSucceeds(getDocs(query(collectionGroup(db(ALICE), 'members'), where('uid', '==', ALICE))));
    await assertFails(getDocs(query(collectionGroup(db(EVE), 'members'), where('uid', '==', ALICE))));
  });

  it('a member can send as themself; spoofing and non-members fail', async () => {
    await assertSucceeds(setDoc(doc(db(ALICE), `conversations/${CID}/messages/m1`), textMessage(ALICE)));
    await assertFails(setDoc(doc(db(ALICE), `conversations/${CID}/messages/m2`), textMessage(BOB)));
    await assertFails(setDoc(doc(db(EVE), `conversations/${CID}/messages/m3`), textMessage(EVE)));
  });

  it('non-members cannot read messages', async () => {
    await seed((f) => setDoc(doc(f, `conversations/${CID}/messages/m1`), { ...textMessage(ALICE), createdAt: Timestamp.now() }));
    await assertFails(getDoc(doc(db(EVE), `conversations/${CID}/messages/m1`)));
  });

  it('rejects client timestamps, oversized text and unknown fields', async () => {
    const f = db(ALICE);
    await assertFails(setDoc(doc(f, `conversations/${CID}/messages/a`), { ...textMessage(ALICE), createdAt: Timestamp.fromDate(new Date('2030-01-01')) }));
    await assertFails(setDoc(doc(f, `conversations/${CID}/messages/b`), textMessage(ALICE, 'x'.repeat(4001))));
    await assertFails(setDoc(doc(f, `conversations/${CID}/messages/c`), { ...textMessage(ALICE), reactionCounts: { x: 9 } }));
  });

  it('location messages need a valid point, and only location messages carry one', async () => {
    const f = db(ALICE);
    const loc = (location) => ({ senderId: ALICE, type: 'location', location, createdAt: serverTimestamp() });
    const at = (id) => doc(f, `conversations/${CID}/messages/${id}`);
    await assertSucceeds(setDoc(at('l1'), loc({ lat: 30.04442, lng: 31.23571, accuracy: 12.5 })));
    await assertSucceeds(setDoc(at('l2'), loc({ lat: -90, lng: 180 })));
    await assertFails(setDoc(at('l3'), loc({ lat: 91, lng: 0 })));
    await assertFails(setDoc(at('l4'), loc({ lat: 0, lng: -181 })));
    await assertFails(setDoc(at('l5'), loc({ lat: '30', lng: 31 })));
    await assertFails(setDoc(at('l6'), loc({ lat: 30 })));
    await assertFails(setDoc(at('l7'), loc({ lat: 30, lng: 31, accuracy: -1 })));
    await assertFails(setDoc(at('l8'), loc({ lat: 30, lng: 31, address: 'home' })));
    await assertFails(setDoc(at('l9'), { senderId: ALICE, type: 'location', createdAt: serverTimestamp() }));
    await assertFails(setDoc(at('l10'), { ...textMessage(ALICE), location: { lat: 1, lng: 2 } }));
  });

  it('blocks sending after either side blocks', async () => {
    await seed((f) => setDoc(doc(f, 'blocks', `${BOB}_${ALICE}`), { blocker: BOB, blocked: ALICE }));
    await assertFails(setDoc(doc(db(ALICE), `conversations/${CID}/messages/m1`), textMessage(ALICE)));
  });

  it('a forwarded message carries forwarded: true and nothing else in that field', async () => {
    const at = (id) => doc(db(ALICE), `conversations/${CID}/messages/${id}`);
    await assertSucceeds(setDoc(at('f1'), { ...textMessage(ALICE), forwarded: true }));
    await assertFails(setDoc(at('f2'), { ...textMessage(ALICE), forwarded: false }));
    await assertFails(setDoc(at('f3'), { ...textMessage(ALICE), forwarded: 'yes' }));
    await assertFails(setDoc(at('f4'), { ...textMessage(ALICE), forwarded: { from: BOB } }));
  });
});

// Other members' apps read these fields, so a value of another type would reach all of them.
describe('the shape of what others will read', () => {
  beforeEach(async () => {
    await seedDirectChat();
    await seed((f) => setDoc(doc(f, `conversations/${CID}/messages/first`), {
      senderId: BOB, type: 'text', text: 'hello', createdAt: Timestamp.now(),
    }));
  });
  const at = (id) => doc(db(ALICE), `conversations/${CID}/messages/${id}`);
  const file = (id, extra = {}) => ({
    storagePath: `${CID}/${id}/photo.jpg`, mime: 'image/jpeg', size: 1200, ...extra,
  });
  const image = (attachments) => ({ senderId: ALICE, type: 'image', attachments, createdAt: serverTimestamp() });

  it('a photo, a voice note and a document as the app sends them', async () => {
    await assertSucceeds(setDoc(at('p1'), { ...image([file('p1', { width: 800, height: 600 })]), text: 'Look' }));
    await assertSucceeds(setDoc(at('v1'), {
      ...image([{ ...file('v1'), mime: 'audio/mp4', durationMs: 1500, waveform: [1, 50, 100] }]), type: 'voice',
    }));
    await assertSucceeds(setDoc(at('d1'), {
      ...image([{ ...file('d1'), mime: 'application/pdf', name: 'Report.pdf' }]), type: 'file',
    }));
  });

  it('a file must be well formed and sit under its own message', async () => {
    await assertFails(setDoc(at('x1'), image(['photo.jpg'])));
    await assertFails(setDoc(at('x2'), image([file('x2', { size: 'big' })])));
    await assertFails(setDoc(at('x3'), image([file('x3', { name: ['a'] })])));
    await assertFails(setDoc(at('x4'), image([file('x4', { url: 'https://example.com/pixel.gif' })])));
    await assertFails(setDoc(at('x5'), image([file('first')])));
    await assertFails(setDoc(at('x6'), image([{ ...file('x6'), storagePath: `other/x6/photo.jpg` }])));
    // An id with signs of a pattern in it still means only its own folder.
    await assertFails(setDoc(at('a|.*'), image([{ ...file('x'), storagePath: 'other/x/photo.jpg' }])));
    await assertFails(setDoc(at('.*'), image([file('first')])));
    await assertFails(setDoc(at('x6b'), image([{ ...file('x6b'), storagePath: `${CID}/x6b/` }])));
    await assertFails(setDoc(at('x6c'), image([{ ...file('x6c'), storagePath: `${CID}/x6c/a/b.jpg` }])));
    await assertFails(setDoc(at('x7'), image([])));
    await assertFails(setDoc(at('x8'), { senderId: ALICE, type: 'image', createdAt: serverTimestamp() }));
    await assertFails(setDoc(at('x9'), { ...textMessage(ALICE), attachments: [file('x9')] }));
  });

  it('a quote names a real message of this chat and its real author', async () => {
    const quote = (replyTo) => ({ ...textMessage(ALICE), replyTo });
    await assertSucceeds(setDoc(at('r1'), quote({ messageId: 'first', senderId: BOB, preview: 'hello' })));
    await assertFails(setDoc(at('r2'), quote({ messageId: 'first', senderId: ALICE, preview: 'hello' })));
    await assertFails(setDoc(at('r3'), quote({ messageId: 'never', senderId: BOB, preview: 'I agree' })));
    await assertFails(setDoc(at('r4'), quote('hello')));
    await assertFails(setDoc(at('r5'), quote({ messageId: 'first', senderId: BOB, preview: 5 })));
    await assertFails(setDoc(at('r6'), quote({ messageId: 'first', senderId: BOB, preview: 'x'.repeat(121) })));
    await assertFails(setDoc(at('r7'), quote({ messageId: 'first', senderId: BOB, preview: 'hello', extra: 1 })));
  });

  it('member state keeps its types', async () => {
    const mine = doc(db(ALICE), `conversations/${CID}/members/${ALICE}`);
    await assertSucceeds(updateDoc(mine, { mutedUntil: Timestamp.fromDate(new Date('9999-01-01')), archived: true }));
    await assertSucceeds(updateDoc(mine, { mutedUntil: null, pinned: false, markedUnread: true }));
    await assertSucceeds(updateDoc(mine, { mutedUntil: deleteField() }));
    await assertFails(updateDoc(mine, { mutedUntil: 'forever' }));
    await assertFails(updateDoc(mine, { pinned: 'yes' }));
    await assertFails(updateDoc(mine, { archived: 1 }));
    await assertFails(updateDoc(mine, { markedUnread: {} }));
  });

  it('the list preview has a known type, and a group description is text', async () => {
    const f = db(ALICE);
    const send = (id, type) => {
      const batch = writeBatch(f);
      batch.set(doc(f, `conversations/${CID}/messages/${id}`), textMessage(ALICE));
      batch.update(doc(f, 'conversations', CID), {
        lastActivityAt: serverTimestamp(),
        lastMessage: { id, senderId: ALICE, type, preview: 'hello', createdAt: serverTimestamp() },
      });
      return batch.commit();
    };
    await assertFails(send('t1', ['text']));
    await assertFails(send('t2', 'video'));
    await assertSucceeds(send('t3', 'text'));
    await seedGroup();
    await assertFails(updateDoc(doc(f, 'conversations', GID), { description: ['a'] }));
    await assertSucceeds(updateDoc(doc(f, 'conversations', GID), { description: 'Summer plans' }));
  });
});

describe('conversation summary (last message preview)', () => {
  beforeEach(seedDirectChat);

  const summary = (sender, id) => ({
    lastActivityAt: serverTimestamp(),
    lastMessage: { id, senderId: sender, type: 'text', preview: 'hello', createdAt: serverTimestamp() },
  });

  it('the sender updates the summary in the same batch as a new message', async () => {
    const f = db(ALICE);
    const batch = writeBatch(f);
    batch.set(doc(f, `conversations/${CID}/messages/m1`), textMessage(ALICE));
    batch.update(doc(f, 'conversations', CID), summary(ALICE, 'm1'));
    await assertSucceeds(batch.commit());
  });

  it('rejects a summary without a new message, or for an old message', async () => {
    await assertFails(updateDoc(doc(db(ALICE), 'conversations', CID), summary(ALICE, 'ghost')));
    await seed((f) => setDoc(doc(f, `conversations/${CID}/messages/old`), { ...textMessage(ALICE), createdAt: Timestamp.now() }));
    await assertFails(updateDoc(doc(db(ALICE), 'conversations', CID), summary(ALICE, 'old')));
  });

  it('rejects a summary that claims another sender', async () => {
    const f = db(ALICE);
    const batch = writeBatch(f);
    batch.set(doc(f, `conversations/${CID}/messages/m1`), textMessage(ALICE));
    batch.update(doc(f, 'conversations', CID), summary(BOB, 'm1'));
    await assertFails(batch.commit());
  });

  it('direct chats cannot be renamed or have members changed', async () => {
    await assertFails(updateDoc(doc(db(ALICE), 'conversations', CID), { memberIds: [ALICE, BOB, EVE] }));
    await assertFails(updateDoc(doc(db(ALICE), 'conversations', CID), { name: 'x' }));
  });
});

describe('reactions', () => {
  beforeEach(async () => {
    await seedDirectChat();
    await seed((f) => setDoc(doc(f, `conversations/${CID}/messages/m1`), {
      senderId: ALICE, type: 'text', text: 'hello', createdAt: Timestamp.now(),
    }));
  });
  const msg = (who) => doc(db(who), `conversations/${CID}/messages/m1`);

  it('a member sets, changes and removes their own reaction', async () => {
    await assertSucceeds(updateDoc(msg(BOB), { [`reactions.${BOB}`]: '👍' }));
    await assertSucceeds(updateDoc(msg(BOB), { [`reactions.${BOB}`]: '👨‍👩‍👧' }));
    await assertSucceeds(updateDoc(msg(ALICE), { [`reactions.${ALICE}`]: '❤️' }));
    await assertSucceeds(updateDoc(msg(BOB), { [`reactions.${BOB}`]: deleteField() }));
  });

  it('nobody can set or remove someone else\'s reaction, or change anything else', async () => {
    await seed((f) => updateDoc(doc(f, `conversations/${CID}/messages/m1`), { [`reactions.${ALICE}`]: '😂' }));
    await assertFails(updateDoc(msg(BOB), { [`reactions.${ALICE}`]: '👎' }));
    await assertFails(updateDoc(msg(BOB), { [`reactions.${ALICE}`]: deleteField() }));
    await assertFails(updateDoc(msg(BOB), { [`reactions.${BOB}`]: '👍', text: 'hacked' }));
    await assertFails(updateDoc(msg(BOB), { [`reactions.${BOB}`]: '' }));
    await assertFails(updateDoc(msg(BOB), { [`reactions.${BOB}`]: 'x'.repeat(17) }));
    await assertFails(updateDoc(msg(BOB), { [`reactions.${BOB}`]: 5 }));
    await assertFails(updateDoc(msg(EVE), { [`reactions.${EVE}`]: '👍' }));
  });

  it('no reactions on a deleted message, or across a block', async () => {
    await seed((f) => setDoc(doc(f, `conversations/${CID}/messages/gone`), {
      senderId: ALICE, type: 'text', deletedForEveryone: true, createdAt: Timestamp.now(),
    }));
    await assertFails(updateDoc(doc(db(BOB), `conversations/${CID}/messages/gone`), { [`reactions.${BOB}`]: '👍' }));
    await seed((f) => setDoc(doc(f, 'blocks', `${ALICE}_${BOB}`), { blocker: ALICE, blocked: BOB, createdAt: Timestamp.now() }));
    await assertFails(updateDoc(msg(BOB), { [`reactions.${BOB}`]: '👍' }));
  });
});

describe('group event lines', () => {
  const line = (f, event, id = `s${Math.random().toString(36).slice(2, 10)}`) =>
    [doc(f, `conversations/${GID}/messages/${id}`), { senderId: null, type: 'system', event, createdAt: serverTimestamp() }];
  const withLine = (batch, f, by, event) => {
    const [ref, body] = line(f, event);
    batch.set(ref, { ...body, senderId: by });
    return batch;
  };
  beforeEach(() => seedGroup());

  it('adding, removing and leaving each carry a matching line', async () => {
    let f = db(CAROL);
    await assertSucceeds(withLine(addMemberBatch(f, CAROL, EVE), f, CAROL, { action: 'add', target: EVE }).commit());
    f = db(CAROL);
    await assertSucceeds(withLine(removeMemberBatch(f, CAROL, EVE, [ALICE, BOB, CAROL, EVE]), f, CAROL, { action: 'remove', target: EVE }).commit());
    f = db(BOB);
    await assertSucceeds(withLine(removeMemberBatch(f, BOB, BOB), f, BOB, { action: 'remove', target: BOB }).commit());
  });

  it('lines that do not match a change are refused', async () => {
    const f = db(CAROL);
    const [ref, body] = line(f, { action: 'add', target: EVE });
    await assertFails(setDoc(ref, { ...body, senderId: CAROL }));
    await assertFails(withLine(addMemberBatch(f, CAROL, EVE), f, CAROL, { action: 'add', target: BOB }).commit());
    await assertFails(withLine(addMemberBatch(f, CAROL, EVE), f, CAROL, { action: 'remove', target: EVE }).commit());
    await assertFails(withLine(addMemberBatch(f, CAROL, EVE), f, ALICE, { action: 'add', target: EVE }).commit());
    const b = addMemberBatch(f, CAROL, EVE);
    const [r2, body2] = line(f, { action: 'add', target: EVE });
    b.set(r2, { ...body2, senderId: CAROL, text: 'Carol is great' });
    await assertFails(b.commit());
  });

  it('role, ownership and rename lines follow the real change', async () => {
    const f = db(ALICE);
    let b = writeBatch(f);
    b.update(doc(f, `conversations/${GID}/members/${BOB}`), { role: 'admin' });
    await assertSucceeds(withLine(b, f, ALICE, { action: 'promote', target: BOB }).commit());
    b = writeBatch(f);
    b.update(doc(f, `conversations/${GID}/members/${BOB}`), { role: 'member' });
    await assertSucceeds(withLine(b, f, ALICE, { action: 'demote', target: BOB }).commit());
    await assertFails(withLine(writeBatch(f), f, ALICE, { action: 'promote', target: BOB }).commit());

    b = writeBatch(f);
    b.update(doc(f, 'conversations', GID), { name: 'Crew' });
    await assertSucceeds(withLine(b, f, ALICE, { action: 'rename', name: 'Crew' }).commit());
    b = writeBatch(f);
    b.update(doc(f, 'conversations', GID), { name: 'Crew', description: 'x' });
    await assertFails(withLine(b, f, ALICE, { action: 'rename', name: 'Crew' }).commit());

    b = writeBatch(f);
    b.update(doc(f, 'conversations', GID), { ownerId: CAROL });
    b.update(doc(f, `conversations/${GID}/members/${CAROL}`), { role: 'owner' });
    b.update(doc(f, `conversations/${GID}/members/${ALICE}`), { role: 'admin' });
    await assertSucceeds(withLine(b, f, ALICE, { action: 'owner', target: CAROL }).commit());
  });

  it('group photo: own photo folder only, editors only, with a matching line', async () => {
    const f = db(ALICE);
    const photo = `${GID}/photo/0f8c2b1e-aaaa-4bbb-8ccc-123456789abc.jpg`;
    let b = writeBatch(f);
    b.update(doc(f, 'conversations', GID), { photoPath: photo });
    await assertSucceeds(withLine(b, f, ALICE, { action: 'photo' }).commit());
    // Another group's file, a message's file, or a bad name.
    for (const bad of ['other/photo/a.jpg', `${GID}/m1/a.jpg`, `${GID}/photo/a.gif`, `${GID}/photo/../x.jpg`]) {
      await assertFails(updateDoc(doc(db(ALICE), 'conversations', GID), { photoPath: bad }));
    }
    // A plain member while only admins may edit info.
    await assertFails(updateDoc(doc(db(BOB), 'conversations', GID), { photoPath: `${GID}/photo/b.jpg` }));
    // A "changed the photo" line without a change, and a removal line.
    await assertFails(withLine(writeBatch(f), f, ALICE, { action: 'photo' }).commit());
    b = writeBatch(f);
    b.update(doc(f, 'conversations', GID), { photoPath: deleteField() });
    await assertSucceeds(withLine(b, f, ALICE, { action: 'photo_removed' }).commit());
  });

  it('no lines in direct chats; lines cannot be deleted for everyone', async () => {
    await seedDirectChat();
    await assertFails(setDoc(doc(db(ALICE), `conversations/${CID}/messages/x1`), {
      senderId: ALICE, type: 'system', event: { action: 'rename', name: 'x' }, createdAt: serverTimestamp(),
    }));
    await seed((f) => setDoc(doc(f, `conversations/${GID}/messages/sys`), {
      senderId: ALICE, type: 'system', event: { action: 'rename', name: 'Team' }, createdAt: Timestamp.now(),
    }));
    await assertFails(updateDoc(doc(db(ALICE), `conversations/${GID}/messages/sys`), { deletedForEveryone: true }));
  });
});

describe('group invite links', () => {
  const CODE = 'Abcdefghij0123456789xy';
  const CODE2 = 'Zbcdefghij0123456789xy';
  const setLink = (f, by, code, old) => {
    const b = writeBatch(f);
    if (old) b.delete(doc(f, 'invites', old));
    if (code) b.set(doc(f, 'invites', code), { cid: GID, createdBy: by, createdAt: serverTimestamp() });
    b.update(doc(f, 'conversations', GID), { inviteCode: code ?? deleteField() });
    return b.commit();
  };
  const joinBatch = (f, who, code, { line = true, members = [ALICE, BOB, CAROL], role = 'member' } = {}) => {
    const b = writeBatch(f);
    b.update(doc(f, 'conversations', GID), {
      memberIds: [...members, who],
      lastMembershipChange: { action: 'join', uid: who, by: who, at: serverTimestamp(), code },
    });
    b.set(doc(f, `conversations/${GID}/members/${who}`), {
      uid: who, role, joinedAt: serverTimestamp(), addedBy: who,
    });
    if (line) {
      b.set(doc(f, `conversations/${GID}/messages/j${who}`), {
        senderId: who, type: 'system', event: { action: 'join' }, createdAt: serverTimestamp(),
      });
    }
    return b;
  };
  beforeEach(() => seedGroup());

  it('whoever may add members creates, resets and turns off the link', async () => {
    // BOB is a plain member and only admins may add members.
    await assertFails(setLink(db(BOB), BOB, CODE));
    await assertSucceeds(setLink(db(CAROL), CAROL, CODE));
    // A reset must remove the old invite in the same batch.
    await assertFails(setLink(db(CAROL), CAROL, CODE2));
    await assertSucceeds(setLink(db(CAROL), CAROL, CODE2, CODE));
    // An invite pointing at another group, or a short code.
    const f = db(ALICE);
    let b = writeBatch(f);
    b.delete(doc(f, 'invites', CODE2));
    b.set(doc(f, 'invites', CODE), { cid: 'other', createdBy: ALICE, createdAt: serverTimestamp() });
    b.update(doc(f, 'conversations', GID), { inviteCode: CODE });
    await assertFails(b.commit());
    await assertFails(setLink(f, ALICE, 'short', CODE2));
    await assertSucceeds(setLink(f, ALICE, null, CODE2));
    // With 'all may add members', a plain member may make one.
    await seedGroup({ addMembers: 'all' });
    await assertSucceeds(setLink(db(BOB), BOB, CODE));
  });

  it('invites are read by code only', async () => {
    await setLink(db(ALICE), ALICE, CODE);
    await assertSucceeds(getDoc(doc(db(EVE), 'invites', CODE)));
    await assertFails(getDocs(collection(db(EVE), 'invites')));
    await assertFails(getDoc(doc(anon(), 'invites', CODE)));
    await assertFails(deleteDoc(doc(db(EVE), 'invites', CODE)));
  });

  it('anyone with the current code joins as a plain member, with a line', async () => {
    await setLink(db(ALICE), ALICE, CODE);
    await assertFails(joinBatch(db(EVE), EVE, CODE2).commit());
    await assertFails(joinBatch(db(EVE), EVE, CODE, { role: 'admin' }).commit());
    await assertFails(joinBatch(db(EVE), EVE, CODE, { members: [ALICE, BOB] }).commit());
    await assertSucceeds(joinBatch(db(EVE), EVE, CODE).commit());
    await assertSucceeds(getDoc(doc(db(EVE), 'conversations', GID)));
    // A member cannot "join" again.
    await assertFails(joinBatch(db(EVE), EVE, CODE, { members: [ALICE, BOB, CAROL, EVE] }).commit());
  });

  it('a reset or turned-off link no longer works; joining someone else fails', async () => {
    await setLink(db(ALICE), ALICE, CODE);
    await setLink(db(ALICE), ALICE, CODE2, CODE);
    await assertFails(joinBatch(db(EVE), EVE, CODE).commit());
    await setLink(db(ALICE), ALICE, null, CODE2);
    await assertFails(joinBatch(db(EVE), EVE, CODE2).commit());
    await setLink(db(ALICE), ALICE, CODE);
    // EVE adding DAN through the link.
    const f = db(EVE);
    const b = writeBatch(f);
    b.update(doc(f, 'conversations', GID), {
      memberIds: [ALICE, BOB, CAROL, 'dan'],
      lastMembershipChange: { action: 'join', uid: 'dan', by: EVE, at: serverTimestamp(), code: CODE },
    });
    b.set(doc(f, `conversations/${GID}/members/dan`), {
      uid: 'dan', role: 'member', joinedAt: serverTimestamp(), addedBy: EVE,
    });
    await assertFails(b.commit());
    // A join line without joining.
    await assertFails(setDoc(doc(db(EVE), `conversations/${GID}/messages/x`), {
      senderId: EVE, type: 'system', event: { action: 'join' }, createdAt: serverTimestamp(),
    }));
  });
});

describe('starred messages', () => {
  const star = (who, owner, cid, mid, extra = {}) => setDoc(doc(db(who), `users/${owner}/starred/${cid}_${mid}`), {
    conversationId: cid, messageId: mid, starredAt: serverTimestamp(), ...extra,
  });
  beforeEach(seedDirectChat);

  it('I star and unstar messages of my chats, privately', async () => {
    await assertSucceeds(star(ALICE, ALICE, CID, 'm1'));
    await assertSucceeds(getDocs(query(collection(db(ALICE), `users/${ALICE}/starred`), where('conversationId', '==', CID))));
    await assertFails(getDoc(doc(db(BOB), `users/${ALICE}/starred/${CID}_m1`)));
    await assertFails(updateDoc(doc(db(ALICE), `users/${ALICE}/starred/${CID}_m1`), { messageId: 'm2' }));
    await assertSucceeds(deleteDoc(doc(db(ALICE), `users/${ALICE}/starred/${CID}_m1`)));
  });

  it('refuses other users, chats I am not in, mismatched ids, client times and extra fields', async () => {
    await assertFails(star(BOB, ALICE, CID, 'm1'));
    await assertFails(star(EVE, EVE, CID, 'm1'));
    await assertFails(setDoc(doc(db(ALICE), `users/${ALICE}/starred/x_m1`), { conversationId: CID, messageId: 'm1', starredAt: serverTimestamp() }));
    await assertFails(star(ALICE, ALICE, CID, 'm1', { starredAt: Timestamp.now() }));
    await assertFails(star(ALICE, ALICE, CID, 'm1', { preview: 'copied text' }));
  });
});

describe('delete for me and clear chat', () => {
  const hide = (who, owner, cid, mid, extra = {}) => setDoc(doc(db(who), `users/${owner}/hiddenMessages/${cid}_${mid}`), {
    conversationId: cid, messageId: mid, hiddenAt: serverTimestamp(), ...extra,
  });
  const clear = (who, owner, cid, at = serverTimestamp()) =>
    setDoc(doc(db(who), `users/${owner}/cleared/${cid}`), { clearedAt: at });
  beforeEach(seedDirectChat);

  it('I hide messages and clear chats of mine, privately', async () => {
    await assertSucceeds(hide(ALICE, ALICE, CID, 'm1'));
    await assertSucceeds(getDocs(query(collection(db(ALICE), `users/${ALICE}/hiddenMessages`), where('conversationId', '==', CID))));
    await assertFails(getDoc(doc(db(BOB), `users/${ALICE}/hiddenMessages/${CID}_m1`)));
    await assertSucceeds(deleteDoc(doc(db(ALICE), `users/${ALICE}/hiddenMessages/${CID}_m1`)));
    await assertSucceeds(clear(ALICE, ALICE, CID));
    await assertSucceeds(clear(ALICE, ALICE, CID));
    await assertFails(getDoc(doc(db(BOB), `users/${ALICE}/cleared/${CID}`)));
  });

  it('refuses others, chats I am not in, mismatched ids, client times and extra fields', async () => {
    await assertFails(hide(BOB, ALICE, CID, 'm1'));
    await assertFails(hide(EVE, EVE, CID, 'm1'));
    await assertFails(setDoc(doc(db(ALICE), `users/${ALICE}/hiddenMessages/x_m1`), { conversationId: CID, messageId: 'm1', hiddenAt: serverTimestamp() }));
    await assertFails(hide(ALICE, ALICE, CID, 'm1', { hiddenAt: Timestamp.now() }));
    await assertFails(hide(ALICE, ALICE, CID, 'm1', { text: 'copy' }));
    await assertFails(clear(EVE, EVE, CID));
    await assertFails(clear(BOB, ALICE, CID));
    await assertFails(clear(ALICE, ALICE, CID, Timestamp.fromDate(new Date('2030-01-01'))));
  });
});

describe('private read watermark (read receipts off)', () => {
  const read = (who, owner, cid, extra = {}) =>
    setDoc(doc(db(who), `users/${owner}/reads/${cid}`), { readAt: serverTimestamp(), ...extra });
  beforeEach(seedDirectChat);

  it('I keep my own read time for my chats, unseen by others', async () => {
    await assertSucceeds(read(ALICE, ALICE, CID));
    await assertSucceeds(read(ALICE, ALICE, CID));
    await assertSucceeds(getDocs(collection(db(ALICE), `users/${ALICE}/reads`)));
    await assertFails(getDoc(doc(db(BOB), `users/${ALICE}/reads/${CID}`)));
  });

  it('refuses others, chats I am not in, client times and extra fields', async () => {
    await assertFails(read(BOB, ALICE, CID));
    await assertFails(read(EVE, EVE, CID));
    await assertFails(read(ALICE, ALICE, CID, { readAt: Timestamp.now() }));
    await assertFails(read(ALICE, ALICE, CID, { messageId: 'm1' }));
  });
});

describe('mentions', () => {
  const at = (who, id) => doc(db(who), `conversations/${CID}/messages/${id}`);
  const people = (n) => Array.from({ length: n }, (_, i) => `u${i}`);
  beforeEach(seedDirectChat);

  it('are a list of at most fifty', async () => {
    await assertSucceeds(setDoc(at(ALICE, 'm1'), { ...textMessage(ALICE), mentions: [BOB] }));
    await assertSucceeds(setDoc(at(ALICE, 'm2'), { ...textMessage(ALICE), mentions: people(50) }));
    await assertFails(setDoc(at(ALICE, 'm3'), { ...textMessage(ALICE), mentions: people(51) }));
    await assertFails(setDoc(at(ALICE, 'm4'), { ...textMessage(ALICE), mentions: BOB }));
  });

  it('cannot be added by an edit, and go away with the message', async () => {
    await seed((f) => setDoc(doc(f, `conversations/${CID}/messages/m5`), {
      senderId: ALICE, type: 'text', text: '@Bob hi', mentions: [BOB], createdAt: Timestamp.now(),
    }));
    await assertFails(updateDoc(at(ALICE, 'm5'), { text: 'x', editedAt: serverTimestamp(), mentions: people(3) }));
    await assertFails(updateDoc(at(ALICE, 'm5'), { deletedForEveryone: true, text: deleteField() }));
    await assertSucceeds(updateDoc(at(ALICE, 'm5'), { deletedForEveryone: true, text: deleteField(), mentions: deleteField() }));
  });
});

describe('search tokens', () => {
  const at = (who, id) => doc(db(who), `conversations/${CID}/messages/${id}`);
  beforeEach(seedDirectChat);

  it('the sender stores tokens with a message and refreshes them on edit', async () => {
    await assertSucceeds(setDoc(at(ALICE, 's1'), { ...textMessage(ALICE, 'meet'), searchTokens: ['meet', 'me', 'mee'] }));
    await assertFails(setDoc(at(ALICE, 's2'), { ...textMessage(ALICE), searchTokens: 'hello' }));
    await assertFails(setDoc(at(ALICE, 's3'), { ...textMessage(ALICE), searchTokens: Array.from({ length: 201 }, (_, i) => `t${i}`) }));
    await seed((f) => setDoc(doc(f, `conversations/${CID}/messages/e1`), {
      senderId: ALICE, type: 'text', text: 'old', searchTokens: ['old', 'ol'], createdAt: Timestamp.now(),
    }));
    await assertSucceeds(updateDoc(at(ALICE, 'e1'), { text: 'new', editedAt: serverTimestamp(), searchTokens: ['new', 'ne'] }));
  });

  it('old messages get tokens once, from their sender only', async () => {
    await seed((f) => setDoc(doc(f, `conversations/${CID}/messages/b1`), {
      senderId: ALICE, type: 'text', text: 'hello', createdAt: Timestamp.fromDate(new Date('2025-01-01')),
    }));
    await assertFails(updateDoc(at(BOB, 'b1'), { searchTokens: ['hello'] }));
    await assertFails(updateDoc(at(ALICE, 'b1'), { searchTokens: [] }));
    await assertSucceeds(updateDoc(at(ALICE, 'b1'), { searchTokens: ['hello', 'he'] }));
    await assertFails(updateDoc(at(ALICE, 'b1'), { searchTokens: ['spam'] }));
  });

  it('delete for everyone must clear the tokens', async () => {
    await seed((f) => setDoc(doc(f, `conversations/${CID}/messages/d1`), {
      senderId: ALICE, type: 'text', text: 'secret', searchTokens: ['secret'], createdAt: Timestamp.now(),
    }));
    await assertFails(updateDoc(at(ALICE, 'd1'), { deletedForEveryone: true, text: deleteField() }));
    await assertSucceeds(updateDoc(at(ALICE, 'd1'), { deletedForEveryone: true, text: deleteField(), searchTokens: deleteField() }));
  });
});

describe('pinned messages', () => {
  const msgs = async (cid, ids, extra = {}) => seed(async (f) => {
    for (const id of ids) {
      await setDoc(doc(f, `conversations/${cid}/messages/${id}`), {
        senderId: ALICE, type: 'text', text: id, createdAt: Timestamp.now(), ...extra,
      });
    }
  });
  const pins = (who, cid, ids) => updateDoc(doc(db(who), 'conversations', cid), { pinnedMessageIds: ids });

  it('either member of a direct chat pins up to 3, newest first, and unpins', async () => {
    await seedDirectChat();
    await msgs(CID, ['m1', 'm2', 'm3', 'm4']);
    await assertSucceeds(pins(ALICE, CID, ['m1']));
    await assertSucceeds(pins(BOB, CID, ['m2', 'm1']));
    await assertSucceeds(pins(ALICE, CID, ['m3', 'm2', 'm1']));
    await assertFails(pins(ALICE, CID, ['m4', 'm3', 'm2', 'm1']));
    // Full: the newest replaces the oldest in one write.
    await assertSucceeds(pins(ALICE, CID, ['m4', 'm3', 'm2']));
    await assertSucceeds(pins(BOB, CID, ['m4', 'm2']));
    await assertSucceeds(pins(BOB, CID, []));
  });

  it('refuses unknown, deleted, duplicate, misplaced pins, outsiders and other fields', async () => {
    await seedDirectChat();
    await msgs(CID, ['m1', 'm2']);
    await msgs(CID, ['gone'], { deletedForEveryone: true });
    await assertFails(pins(ALICE, CID, ['nope']));
    await assertFails(pins(ALICE, CID, ['gone']));
    await assertFails(pins(ALICE, CID, ['m1', 'm1']));
    await assertSucceeds(pins(ALICE, CID, ['m1']));
    await assertFails(pins(ALICE, CID, ['m1', 'm2']));
    await assertFails(pins(ALICE, CID, 'm2'));
    await assertFails(pins(EVE, CID, ['m2', 'm1']));
    await assertFails(updateDoc(doc(db(ALICE), 'conversations', CID), { pinnedMessageIds: ['m2', 'm1'], name: 'x' }));
  });

  it('a block stops pinning in a direct chat', async () => {
    await seedDirectChat();
    await msgs(CID, ['m1']);
    await seed((f) => setDoc(doc(f, 'blocks', `${BOB}_${ALICE}`), { blocker: BOB, blocked: ALICE }));
    await assertFails(pins(ALICE, CID, ['m1']));
  });

  it('in groups, pinning follows the edit-info permission', async () => {
    await seedGroup();
    await msgs(GID, ['g1', 'g2']);
    await assertFails(pins(BOB, GID, ['g1']));
    await assertSucceeds(pins(CAROL, GID, ['g1']));
    await assertFails(pins(BOB, GID, []));
    await seed((f) => updateDoc(doc(f, 'conversations', GID), { 'permissions.editInfo': 'all' }));
    await assertSucceeds(pins(BOB, GID, ['g2', 'g1']));
  });
});

describe('editing and deleting messages', () => {
  beforeEach(async () => {
    await seedDirectChat();
    await seed((f) => setDoc(doc(f, `conversations/${CID}/messages/m1`), {
      senderId: ALICE, type: 'text', text: 'hello', createdAt: Timestamp.now(),
    }));
  });

  it('the sender edits within 15 minutes; others cannot', async () => {
    await assertSucceeds(updateDoc(doc(db(ALICE), `conversations/${CID}/messages/m1`), { text: 'hi', editedAt: serverTimestamp() }));
    await assertFails(updateDoc(doc(db(BOB), `conversations/${CID}/messages/m1`), { text: 'x', editedAt: serverTimestamp() }));
  });

  it('edits after 15 minutes fail', async () => {
    await seed((f) => setDoc(doc(f, `conversations/${CID}/messages/old`), {
      senderId: ALICE, type: 'text', text: 'old', createdAt: Timestamp.fromMillis(Date.now() - 16 * 60 * 1000),
    }));
    await assertFails(updateDoc(doc(db(ALICE), `conversations/${CID}/messages/old`), { text: 'new', editedAt: serverTimestamp() }));
  });

  it('delete for everyone must clear the content', async () => {
    const { deleteField } = await import('firebase/firestore');
    await assertFails(updateDoc(doc(db(ALICE), `conversations/${CID}/messages/m1`), { deletedForEveryone: true }));
    await assertSucceeds(updateDoc(doc(db(ALICE), `conversations/${CID}/messages/m1`), { deletedForEveryone: true, text: deleteField() }));
  });

  it('delete for everyone of my last message also blanks the list preview, in one batch', async () => {
    const at = Timestamp.now();
    const last = (sender, id, preview) => ({ id, senderId: sender, type: 'text', preview, createdAt: at });
    await seed((f) => updateDoc(doc(f, 'conversations', CID), { lastMessage: last(ALICE, 'm1', 'hello') }));
    const blank = { lastMessage: last(ALICE, 'm1', 'This message was deleted') };
    const del = { deletedForEveryone: true, text: deleteField() };
    const f = db(ALICE);

    // Preview alone (message not deleted) fails; any other wording fails.
    await assertFails(updateDoc(doc(f, 'conversations', CID), blank));
    const wrong = writeBatch(f);
    wrong.update(doc(f, `conversations/${CID}/messages/m1`), del);
    wrong.update(doc(f, 'conversations', CID), { lastMessage: last(ALICE, 'm1', 'gone, but here is a new text') });
    await assertFails(wrong.commit());
    // Pointing the summary at another message fails.
    const moved = writeBatch(f);
    moved.update(doc(f, `conversations/${CID}/messages/m1`), del);
    moved.update(doc(f, 'conversations', CID), { lastMessage: last(ALICE, 'm2', 'This message was deleted') });
    await assertFails(moved.commit());

    const ok = writeBatch(f);
    ok.update(doc(f, `conversations/${CID}/messages/m1`), del);
    ok.update(doc(f, 'conversations', CID), blank);
    await assertSucceeds(ok.commit());
  });

  it('cannot blank the preview of someone else\'s last message', async () => {
    await seed(async (f) => {
      await setDoc(doc(f, `conversations/${CID}/messages/b1`), { senderId: BOB, type: 'text', text: 'hi', createdAt: Timestamp.now() });
      await updateDoc(doc(f, 'conversations', CID), {
        lastMessage: { id: 'b1', senderId: BOB, type: 'text', preview: 'hi', createdAt: Timestamp.now() },
      });
    });
    const f = db(ALICE);
    const b = writeBatch(f);
    b.update(doc(f, `conversations/${CID}/messages/m1`), { deletedForEveryone: true, text: deleteField() });
    b.update(doc(f, 'conversations', CID), {
      lastMessage: { id: 'b1', senderId: BOB, type: 'text', preview: 'This message was deleted', createdAt: Timestamp.now() },
    });
    await assertFails(b.commit());
  });

  it('editing my last message also refreshes the list preview, in one batch', async () => {
    const at = Timestamp.now();
    const last = (id, preview) => ({ id, senderId: ALICE, type: 'text', preview, createdAt: at });
    await seed((f) => updateDoc(doc(f, 'conversations', CID), { lastMessage: last('m1', 'hello') }));
    const f = db(ALICE);
    const editMsg = { text: 'hello, edited', editedAt: serverTimestamp() };

    // Preview alone, or pointing at another message, fails.
    await assertFails(updateDoc(doc(f, 'conversations', CID), { lastMessage: last('m1', 'sneaky') }));
    const moved = writeBatch(f);
    moved.update(doc(f, `conversations/${CID}/messages/m1`), editMsg);
    moved.update(doc(f, 'conversations', CID), { lastMessage: last('m2', 'hello, edited') });
    await assertFails(moved.commit());
    // An empty preview fails.
    const empty = writeBatch(f);
    empty.update(doc(f, `conversations/${CID}/messages/m1`), editMsg);
    empty.update(doc(f, 'conversations', CID), { lastMessage: last('m1', '') });
    await assertFails(empty.commit());

    const ok = writeBatch(f);
    ok.update(doc(f, `conversations/${CID}/messages/m1`), editMsg);
    ok.update(doc(f, 'conversations', CID), { lastMessage: last('m1', 'hello, edited') });
    await assertSucceeds(ok.commit());
  });

  it('only text messages can be edited, and not once deleted', async () => {
    await seed(async (f) => {
      await setDoc(doc(f, `conversations/${CID}/messages/img`), {
        senderId: ALICE, type: 'image', text: 'caption', attachments: [], createdAt: Timestamp.now(),
      });
      await setDoc(doc(f, `conversations/${CID}/messages/gone`), {
        senderId: ALICE, type: 'text', deletedForEveryone: true, createdAt: Timestamp.now(),
      });
    });
    const f = db(ALICE);
    await assertFails(updateDoc(doc(f, `conversations/${CID}/messages/img`), { text: 'new caption', editedAt: serverTimestamp() }));
    await assertFails(updateDoc(doc(f, `conversations/${CID}/messages/gone`), { text: 'back', editedAt: serverTimestamp() }));
  });

  it('delete for everyone fails after an hour', async () => {
    await seed((f) => setDoc(doc(f, `conversations/${CID}/messages/old`), {
      senderId: ALICE, type: 'text', text: 'old', createdAt: Timestamp.fromMillis(Date.now() - 61 * 60 * 1000),
    }));
    await assertFails(updateDoc(doc(db(ALICE), `conversations/${CID}/messages/old`), { deletedForEveryone: true, text: deleteField() }));
  });

  it('others cannot delete for everyone; messages are never hard-deleted', async () => {
    const { deleteField } = await import('firebase/firestore');
    await assertFails(updateDoc(doc(db(BOB), `conversations/${CID}/messages/m1`), { deletedForEveryone: true, text: deleteField() }));
    await assertFails(deleteDoc(doc(db(ALICE), `conversations/${CID}/messages/m1`)));
  });
});

describe('personal member state', () => {
  beforeEach(seedDirectChat);

  it('a member updates their own watermark and list flags with server time', async () => {
    await assertSucceeds(updateDoc(doc(db(ALICE), `conversations/${CID}/members/${ALICE}`), { lastReadAt: serverTimestamp(), pinned: true }));
  });

  it('rejects forged watermarks, role changes and editing another member', async () => {
    await assertFails(updateDoc(doc(db(ALICE), `conversations/${CID}/members/${ALICE}`), { lastReadAt: Timestamp.fromDate(new Date('2030-01-01')) }));
    await assertFails(updateDoc(doc(db(ALICE), `conversations/${CID}/members/${ALICE}`), { role: 'owner' }));
    await assertFails(updateDoc(doc(db(ALICE), `conversations/${CID}/members/${BOB}`), { archived: true }));
  });
  it('delivery stamps: own, server time only', async () => {
    const mine = doc(db(ALICE), `conversations/${CID}/members/${ALICE}`);
    await assertSucceeds(updateDoc(mine, { lastDeliveredAt: serverTimestamp() }));
    await assertFails(updateDoc(mine, { lastDeliveredAt: Timestamp.fromDate(new Date('2030-01-01')) }));
    await assertFails(updateDoc(doc(db(ALICE), `conversations/${CID}/members/${BOB}`), { lastDeliveredAt: serverTimestamp() }));
  });
});

// ---------- groups ----------

describe('group creation', () => {
  const groupBatch = (f, creator, overrides = {}) => {
    const batch = writeBatch(f);
    batch.set(doc(f, 'conversations', GID), {
      type: 'group', name: 'Team', ownerId: creator, memberIds: [creator],
      permissions: { send: 'all', addMembers: 'admins', editInfo: 'admins' },
      createdBy: creator, createdAt: serverTimestamp(), lastActivityAt: serverTimestamp(), typingKey: TYPING_KEY,
      ...overrides,
    });
    batch.set(doc(f, `conversations/${GID}/members/${creator}`), {
      uid: creator, role: 'owner', joinedAt: serverTimestamp(), addedBy: creator,
    });
    return batch;
  };

  it('the creator starts a group as its only member and owner', async () => {
    await assertSucceeds(groupBatch(db(ALICE), ALICE).commit());
  });

  it('rejects pre-filled members, a foreign owner, or a missing typing key', async () => {
    await assertFails(groupBatch(db(ALICE), ALICE, { memberIds: [ALICE, BOB] }).commit());
    await assertFails(groupBatch(db(ALICE), ALICE, { ownerId: BOB }).commit());
    await assertFails(groupBatch(db(ALICE), ALICE, { typingKey: 'short' }).commit());
  });
});

describe('group membership', () => {
  it('an admin adds a member together with their member doc', async () => {
    await seedGroup();
    await assertSucceeds(addMemberBatch(db(CAROL), CAROL, EVE).commit());
  });

  it('a plain member cannot add when addMembers is admins-only', async () => {
    await seedGroup();
    await assertFails(addMemberBatch(db(BOB), BOB, EVE).commit());
  });

  it('a plain member can add when addMembers is all', async () => {
    await seedGroup({ addMembers: 'all' });
    await assertSucceeds(addMemberBatch(db(BOB), BOB, EVE).commit());
  });

  it('cannot add a user who blocked the adder', async () => {
    await seedGroup();
    await seed((f) => setDoc(doc(f, 'blocks', `${EVE}_${CAROL}`), { blocker: EVE, blocked: CAROL }));
    await assertFails(addMemberBatch(db(CAROL), CAROL, EVE).commit());
  });

  it('cannot add without the member doc, or sneak in an admin role', async () => {
    await seedGroup();
    await assertFails(updateDoc(doc(db(CAROL), 'conversations', GID), {
      memberIds: [ALICE, BOB, CAROL, EVE],
      lastMembershipChange: { action: 'add', uid: EVE, by: CAROL, at: serverTimestamp() },
    }));
    const f = db(CAROL);
    const batch = writeBatch(f);
    batch.update(doc(f, 'conversations', GID), {
      memberIds: [ALICE, BOB, CAROL, EVE],
      lastMembershipChange: { action: 'add', uid: EVE, by: CAROL, at: serverTimestamp() },
    });
    batch.set(doc(f, `conversations/${GID}/members/${EVE}`), { uid: EVE, role: 'admin', joinedAt: serverTimestamp(), addedBy: CAROL });
    await assertFails(batch.commit());
  });

  it('a member can leave; the owner cannot leave without transferring', async () => {
    await seedGroup();
    await assertSucceeds(removeMemberBatch(db(BOB), BOB, BOB).commit());
    await assertFails(removeMemberBatch(db(ALICE), ALICE, ALICE, [ALICE, CAROL]).commit());
  });

  it('an admin removes a member; a member cannot remove others; an admin cannot remove an admin', async () => {
    await seedGroup();
    await assertFails(removeMemberBatch(db(BOB), BOB, CAROL).commit());
    await assertSucceeds(removeMemberBatch(db(CAROL), CAROL, BOB).commit());
    await seedGroup();
    await seed((f) => setDoc(doc(f, `conversations/${GID}/members/${BOB}`), { uid: BOB, role: 'admin' }));
    await assertFails(removeMemberBatch(db(CAROL), CAROL, BOB).commit());
  });

  it('removed members lose access', async () => {
    await seedGroup();
    await removeMemberBatch(db(CAROL), CAROL, BOB).commit();
    await assertFails(getDoc(doc(db(BOB), 'conversations', GID)));
    await assertFails(setDoc(doc(db(BOB), `conversations/${GID}/messages/m1`), textMessage(BOB)));
  });
});

describe('group roles and settings', () => {
  it('admins promote members; members cannot promote themselves', async () => {
    await seedGroup();
    await assertFails(updateDoc(doc(db(BOB), `conversations/${GID}/members/${BOB}`), { role: 'admin' }));
    await assertSucceeds(updateDoc(doc(db(CAROL), `conversations/${GID}/members/${BOB}`), { role: 'admin' }));
  });

  it('only the owner demotes admins; nobody grants owner directly', async () => {
    await seedGroup();
    await seed((f) => setDoc(doc(f, `conversations/${GID}/members/${BOB}`), { uid: BOB, role: 'admin' }));
    await assertFails(updateDoc(doc(db(CAROL), `conversations/${GID}/members/${BOB}`), { role: 'member' }));
    await assertSucceeds(updateDoc(doc(db(ALICE), `conversations/${GID}/members/${BOB}`), { role: 'member' }));
    await assertFails(updateDoc(doc(db(CAROL), `conversations/${GID}/members/${CAROL}`), { role: 'owner' }));
  });

  it('the owner transfers ownership atomically', async () => {
    await seedGroup();
    const f = db(ALICE);
    const batch = writeBatch(f);
    batch.update(doc(f, 'conversations', GID), { ownerId: BOB });
    batch.update(doc(f, `conversations/${GID}/members/${BOB}`), { role: 'owner' });
    batch.update(doc(f, `conversations/${GID}/members/${ALICE}`), { role: 'admin' });
    await assertSucceeds(batch.commit());
  });

  it('a non-owner cannot transfer ownership', async () => {
    await seedGroup();
    const f = db(CAROL);
    const batch = writeBatch(f);
    batch.update(doc(f, 'conversations', GID), { ownerId: CAROL });
    batch.update(doc(f, `conversations/${GID}/members/${CAROL}`), { role: 'owner' });
    await assertFails(batch.commit());
  });

  it('editInfo and send permissions are enforced', async () => {
    await seedGroup({ send: 'admins' });
    await assertFails(updateDoc(doc(db(BOB), 'conversations', GID), { name: 'Renamed' }));
    await assertSucceeds(updateDoc(doc(db(CAROL), 'conversations', GID), { name: 'Renamed' }));
    await assertFails(setDoc(doc(db(BOB), `conversations/${GID}/messages/m1`), textMessage(BOB)));
    await assertSucceeds(setDoc(doc(db(CAROL), `conversations/${GID}/messages/m2`), textMessage(CAROL)));
  });

  it('only admins change permissions, and only to valid values', async () => {
    await seedGroup();
    await assertFails(updateDoc(doc(db(BOB), 'conversations', GID), { permissions: { send: 'all', addMembers: 'all', editInfo: 'all' } }));
    await assertFails(updateDoc(doc(db(CAROL), 'conversations', GID), { permissions: { send: 'everyone' } }));
    await assertSucceeds(updateDoc(doc(db(CAROL), 'conversations', GID), { permissions: { send: 'admins', addMembers: 'all', editInfo: 'admins' } }));
  });

  it('pins in groups are admin-only', async () => {
    await seedGroup();
    await seed((f) => setDoc(doc(f, `conversations/${GID}/messages/m1`), { ...textMessage(BOB), createdAt: Timestamp.now() }));
    const pin = (u) => ({ pinnedBy: u, pinnedAt: serverTimestamp() });
    await assertFails(setDoc(doc(db(BOB), `conversations/${GID}/pins/m1`), pin(BOB)));
    await assertSucceeds(setDoc(doc(db(CAROL), `conversations/${GID}/pins/m1`), pin(CAROL)));
  });
});

// ---------- reactions, profiles, blocks, reports ----------

describe('reactions', () => {
  beforeEach(async () => {
    await seedDirectChat();
    await seed((f) => setDoc(doc(f, `conversations/${CID}/messages/m1`), { ...textMessage(ALICE), createdAt: Timestamp.now() }));
  });

  it('a member reacts under their own uid only', async () => {
    const r = { emoji: '❤️', updatedAt: serverTimestamp() };
    await assertSucceeds(setDoc(doc(db(BOB), `conversations/${CID}/messages/m1/reactions/${BOB}`), r));
    await assertFails(setDoc(doc(db(BOB), `conversations/${CID}/messages/m1/reactions/${ALICE}`), r));
    await assertFails(setDoc(doc(db(EVE), `conversations/${CID}/messages/m1/reactions/${EVE}`), r));
  });
});

describe('users, profiles and usernames', () => {
  it('private user docs and device tokens are owner-only', async () => {
    await seed(async (f) => {
      await setDoc(doc(f, 'users', ALICE), { settings: {} });
      await setDoc(doc(f, `users/${ALICE}/devices/d1`), { fcmToken: 't' });
    });
    await assertSucceeds(getDoc(doc(db(ALICE), 'users', ALICE)));
    await assertFails(getDoc(doc(db(BOB), 'users', ALICE)));
    await assertFails(getDoc(doc(db(BOB), `users/${ALICE}/devices/d1`)));
  });

  it('usernames are claimed once, for yourself, and released only by the owner', async () => {
    await assertSucceeds(setDoc(doc(db(ALICE), 'usernames', 'alice_1'), { uid: ALICE }));
    await assertFails(setDoc(doc(db(BOB), 'usernames', 'alice_1'), { uid: BOB }));
    await assertFails(setDoc(doc(db(BOB), 'usernames', 'bob_x'), { uid: ALICE }));
    await assertFails(setDoc(doc(db(BOB), 'usernames', 'Bad Name'), { uid: BOB }));
    await assertFails(deleteDoc(doc(db(BOB), 'usernames', 'alice_1')));
    await assertSucceeds(deleteDoc(doc(db(ALICE), 'usernames', 'alice_1')));
  });

  it('claim and profile can be written in one batch; foreign claims are rejected', async () => {
    const profile = (username) => ({
      displayName: 'Alice', username, usernameLower: username.toLowerCase(),
      searchName: 'alice', updatedAt: serverTimestamp(),
    });
    const f = db(ALICE);
    const batch = writeBatch(f);
    batch.set(doc(f, 'usernames', 'alice_1'), { uid: ALICE });
    batch.set(doc(f, 'profiles', ALICE), profile('alice_1'));
    await assertSucceeds(batch.commit());
    await assertFails(setDoc(doc(db(BOB), 'profiles', BOB), profile('alice_1')));
  });

  it('name and bio: shown name drives search, bounded sizes, own profile only', async () => {
    await seed(async (f) => {
      await setDoc(doc(f, 'usernames', 'alice_1'), { uid: ALICE });
      await setDoc(doc(f, 'profiles', ALICE), {
        displayName: 'Alice', username: 'alice_1', usernameLower: 'alice_1', searchName: 'alice',
      });
    });
    const edit = (changes, who = ALICE) =>
      updateDoc(doc(db(who), 'profiles', ALICE), { ...changes, updatedAt: serverTimestamp() });
    await assertSucceeds(edit({ displayName: 'Alice Smith', searchName: 'alice smith', bio: 'Hi there' }));
    await assertSucceeds(edit({ bio: deleteField() }));
    await assertSucceeds(edit({ displayName: 'سارة', searchName: 'سارة' }));
    // Search terms that differ from the name, empty or long names, long or non-text bios.
    await assertFails(edit({ displayName: 'Alice', searchName: 'admin' }));
    await assertFails(edit({ displayName: '', searchName: '' }));
    await assertFails(edit({ displayName: 'x'.repeat(61), searchName: 'x'.repeat(61) }));
    await assertFails(edit({ bio: 'b'.repeat(141) }));
    await assertFails(edit({ bio: 42 }));
    await assertFails(edit({ bio: 'hi' }, BOB));
  });

  it('profile delete: only your own', async () => {
    await seed(async (f) => {
      await setDoc(doc(f, 'profiles', ALICE), {
        displayName: 'Alice', username: 'alice_1', usernameLower: 'alice_1', searchName: 'alice',
      });
    });
    await assertFails(deleteDoc(doc(db(BOB), 'profiles', ALICE)));
    await assertSucceeds(deleteDoc(doc(db(ALICE), 'profiles', ALICE)));
  });

  it('profile photo: only a file in your own photo folder', async () => {
    await seed(async (f) => {
      await setDoc(doc(f, 'usernames', 'alice_1'), { uid: ALICE });
      await setDoc(doc(f, 'profiles', ALICE), {
        displayName: 'Alice', username: 'alice_1', usernameLower: 'alice_1', searchName: 'alice',
      });
    });
    const photo = (photoPath) =>
      updateDoc(doc(db(ALICE), 'profiles', ALICE), { photoPath, updatedAt: serverTimestamp() });
    await assertSucceeds(photo(`profiles/${ALICE}/0a1b-2c.jpg`));
    await assertSucceeds(photo(deleteField()));
    await assertFails(photo(`profiles/${BOB}/0a1b-2c.jpg`));
    await assertFails(photo(`${GID}/photo/0a1b-2c.jpg`));
    await assertFails(photo(`profiles/${ALICE}/x/0a1b.jpg`));
    await assertFails(photo(`profiles/${ALICE}/0a1b.gif`));
    await assertFails(photo(42));
    await assertFails(updateDoc(doc(db(BOB), 'profiles', ALICE), {
      photoPath: `profiles/${ALICE}/0a1b.jpg`, updatedAt: serverTimestamp(),
    }));
  });
});

describe('blocks', () => {
  it('a user blocks under their own id; the blocked user cannot see or remove it', async () => {
    const block = { blocker: ALICE, blocked: EVE, createdAt: serverTimestamp() };
    await assertSucceeds(setDoc(doc(db(ALICE), 'blocks', `${ALICE}_${EVE}`), block));
    await assertFails(setDoc(doc(db(EVE), 'blocks', `${ALICE}_${BOB}`), { ...block, blocked: BOB }));
    await assertFails(getDoc(doc(db(EVE), 'blocks', `${ALICE}_${EVE}`)));
    await assertFails(deleteDoc(doc(db(EVE), 'blocks', `${ALICE}_${EVE}`)));
    await assertSucceeds(deleteDoc(doc(db(ALICE), 'blocks', `${ALICE}_${EVE}`)));
  });
});

describe('reports', () => {
  it('users file reports but cannot read them or file as someone else', async () => {
    await assertSucceeds(setDoc(doc(db(ALICE), 'reports', 'r1'), {
      reporterId: ALICE, targetUid: EVE, reason: 'spam', createdAt: serverTimestamp(),
    }));
    await assertFails(getDoc(doc(db(ALICE), 'reports', 'r1')));
    await assertFails(setDoc(doc(db(ALICE), 'reports', 'r2'), {
      reporterId: BOB, targetUid: EVE, reason: 'spam', createdAt: serverTimestamp(),
    }));
  });
});

// Exact write shapes used by FirestoreConversationRepository (array transforms, deleteField).
describe('group writes as the app sends them', () => {
  const change = (action, uid, by) => ({ action, uid, by, at: serverTimestamp() });

  it('createGroup: owner-only group with description, then arrayUnion additions', async () => {
    const f = db(ALICE);
    const gid = 'g_abcdefghijklmnopqrst';
    const create = writeBatch(f);
    create.set(doc(f, 'conversations', gid), {
      type: 'group', name: 'Trip', description: 'Summer plans', ownerId: ALICE,
      permissions: { send: 'all', addMembers: 'admins', editInfo: 'admins' }, memberIds: [ALICE],
      createdBy: ALICE, createdAt: serverTimestamp(), lastActivityAt: serverTimestamp(), typingKey: TYPING_KEY,
    });
    create.set(doc(f, `conversations/${gid}/members/${ALICE}`), {
      uid: ALICE, role: 'owner', joinedAt: serverTimestamp(), addedBy: ALICE,
    });
    await assertSucceeds(create.commit());
    for (const m of [BOB, CAROL]) {
      const add = writeBatch(f);
      add.update(doc(f, 'conversations', gid), { memberIds: arrayUnion(m), lastMembershipChange: change('add', m, ALICE) });
      add.set(doc(f, `conversations/${gid}/members/${m}`), { uid: m, role: 'member', joinedAt: serverTimestamp(), addedBy: ALICE });
      await assertSucceeds(add.commit());
    }
  });

  it('removeMember with arrayRemove: leave, and admin removal', async () => {
    await seedGroup();
    const f = db(BOB);
    const leave = writeBatch(f);
    leave.update(doc(f, 'conversations', GID), { memberIds: arrayRemove(BOB), lastMembershipChange: change('remove', BOB, BOB) });
    leave.delete(doc(f, `conversations/${GID}/members/${BOB}`));
    await assertSucceeds(leave.commit());
    // A removed member can no longer read the group.
    await assertFails(getDoc(doc(f, 'conversations', GID)));
  });

  it('the owner cannot leave with arrayRemove', async () => {
    await seedGroup();
    const f = db(ALICE);
    const leave = writeBatch(f);
    leave.update(doc(f, 'conversations', GID), { memberIds: arrayRemove(ALICE), lastMembershipChange: change('remove', ALICE, ALICE) });
    leave.delete(doc(f, `conversations/${GID}/members/${ALICE}`));
    await assertFails(leave.commit());
  });

  it('transferOwnership batch, after which the old owner can leave', async () => {
    await seedGroup();
    const f = db(ALICE);
    const t = writeBatch(f);
    t.update(doc(f, 'conversations', GID), { ownerId: BOB });
    t.update(doc(f, `conversations/${GID}/members/${BOB}`), { role: 'owner' });
    t.update(doc(f, `conversations/${GID}/members/${ALICE}`), { role: 'admin' });
    await assertSucceeds(t.commit());
    const leave = writeBatch(f);
    leave.update(doc(f, 'conversations', GID), { memberIds: arrayRemove(ALICE), lastMembershipChange: change('remove', ALICE, ALICE) });
    leave.delete(doc(f, `conversations/${GID}/members/${ALICE}`));
    await assertSucceeds(leave.commit());
  });

  it('updateGroupInfo may clear the description with deleteField', async () => {
    await seedGroup();
    await assertSucceeds(updateDoc(doc(db(CAROL), 'conversations', GID), { name: 'Team 2', description: deleteField() }));
    await assertFails(updateDoc(doc(db(BOB), 'conversations', GID), { name: 'Hijack', description: deleteField() }));
  });
});
