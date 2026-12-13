// Realtime Database rules tests: presence sessions, last seen, privacy, typing.
import { after, before, beforeEach, describe, it } from 'node:test';
import { readFileSync } from 'node:fs';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import { get, ref, remove, serverTimestamp, set } from 'firebase/database';

const TYPING_KEY = 'tk_0123456789abcdefghijkl';
let env;
const rtdb = (uid) => env.authenticatedContext(uid).database();
const anon = () => env.unauthenticatedContext().database();

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-chat',
    database: { rules: readFileSync('../../database.rules.json', 'utf8') },
  });
});
after(async () => env.cleanup());
beforeEach(async () => env.clearDatabase());

const session = { connectedAt: serverTimestamp(), platform: 'android' };

describe('presence sessions', () => {
  it('users write only their own sessions', async () => {
    await assertSucceeds(set(ref(rtdb('alice'), 'status/alice/sessions/s1'), session));
    await assertFails(set(ref(rtdb('eve'), 'status/alice/sessions/s2'), session));
    await assertSucceeds(remove(ref(rtdb('alice'), 'status/alice/sessions/s1')));
  });

  it('rejects malformed or future sessions', async () => {
    await assertFails(set(ref(rtdb('alice'), 'status/alice/sessions/s1'), { platform: 'android' }));
    await assertFails(set(ref(rtdb('alice'), 'status/alice/sessions/s1'), { connectedAt: Date.now() + 3600e3, platform: 'android' }));
  });

  it('online status is visible unless the user chose nobody', async () => {
    await assertSucceeds(get(ref(rtdb('bob'), 'status/alice')));
    await assertFails(get(ref(anon(), 'status/alice')));
    await set(ref(rtdb('alice'), 'privacy/alice'), { online: 'nobody', lastSeen: 'nobody' });
    await assertFails(get(ref(rtdb('bob'), 'status/alice')));
    await assertFails(get(ref(rtdb('bob'), 'lastSeen/alice')));
    await assertSucceeds(get(ref(rtdb('alice'), 'status/alice')));
  });

  it('privacy settings accept only known values and only from the owner', async () => {
    await assertFails(set(ref(rtdb('alice'), 'privacy/alice'), { online: 'friends', lastSeen: 'everyone' }));
    await assertFails(set(ref(rtdb('eve'), 'privacy/alice'), { online: 'everyone', lastSeen: 'everyone' }));
  });

  it('last seen is server time written by the owner', async () => {
    await assertSucceeds(set(ref(rtdb('alice'), 'lastSeen/alice'), serverTimestamp()));
    await assertFails(set(ref(rtdb('alice'), 'lastSeen/alice'), Date.now() + 3600e3));
    await assertFails(set(ref(rtdb('eve'), 'lastSeen/alice'), serverTimestamp()));
  });
});

describe('typing', () => {
  it('requires a long conversation key and only your own uid', async () => {
    await assertSucceeds(set(ref(rtdb('alice'), `typing/${TYPING_KEY}/alice`), serverTimestamp()));
    await assertFails(set(ref(rtdb('alice'), `typing/${TYPING_KEY}/bob`), serverTimestamp()));
    await assertFails(set(ref(rtdb('alice'), 'typing/short/alice'), serverTimestamp()));
    await assertFails(get(ref(rtdb('bob'), 'typing')));
    await assertSucceeds(get(ref(rtdb('bob'), `typing/${TYPING_KEY}`)));
  });
});

describe('block mirror', () => {
  it('only the blocker writes and reads their own block list', async () => {
    await assertSucceeds(set(ref(rtdb('alice'), 'blocks/alice/bob'), true));
    await assertFails(set(ref(rtdb('eve'), 'blocks/alice/eve'), true));
    await assertFails(set(ref(rtdb('alice'), 'blocks/alice/alice'), true));
    await assertFails(set(ref(rtdb('alice'), 'blocks/alice/bob'), 'yes'));
    await assertSucceeds(get(ref(rtdb('alice'), 'blocks/alice')));
    await assertFails(get(ref(rtdb('bob'), 'blocks/alice')), 'the blocked person cannot see the list');
    await assertSucceeds(remove(ref(rtdb('alice'), 'blocks/alice/bob')));
  });

  it('a block hides presence and last seen in both directions, and only between those two', async () => {
    await set(ref(rtdb('alice'), 'status/alice/sessions/s1'), session);
    await set(ref(rtdb('bob'), 'status/bob/sessions/s1'), session);
    await set(ref(rtdb('alice'), 'blocks/alice/bob'), true);

    await assertFails(get(ref(rtdb('bob'), 'status/alice')), 'blocked person cannot see the blocker');
    await assertFails(get(ref(rtdb('bob'), 'lastSeen/alice')));
    await assertFails(get(ref(rtdb('alice'), 'status/bob')), 'blocker does not see the blocked person');
    await assertFails(get(ref(rtdb('alice'), 'lastSeen/bob')));
    await assertSucceeds(get(ref(rtdb('carol'), 'status/alice')), 'others are unaffected');
    await assertSucceeds(get(ref(rtdb('alice'), 'status/alice')), 'own presence stays readable');

    await remove(ref(rtdb('alice'), 'blocks/alice/bob'));
    await assertSucceeds(get(ref(rtdb('bob'), 'status/alice')), 'unblock restores access');
  });
});
