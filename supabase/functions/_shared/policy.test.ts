// Run: node --test --experimental-strip-types supabase/functions/_shared/policy.test.ts
import { test } from 'node:test';
import assert from 'node:assert/strict';
import {
  forwardPaths,
  groupPhotoExtension,
  mayEditGroupInfo,
  sanitizeFileName,
  sizeLimitFor,
  mayUploadFor,
  mayViewProfilePhoto,
  profilePhotoOwner,
  stalePhotoPaths,
} from './media_policy.ts';
import { buildContent, forEachLimited, isMuted, langOf, mentionsOf } from './notify_policy.ts';
import { previewFor, validInviteCode } from './invite_policy.ts';

test('size limits per content type', () => {
  assert.equal(sizeLimitFor('image/jpeg'), 15 * 1024 * 1024);
  assert.equal(sizeLimitFor('audio/m4a'), 10 * 1024 * 1024);
  assert.equal(sizeLimitFor('application/pdf'), 50 * 1024 * 1024);
  assert.equal(sizeLimitFor('application/x-msdownload'), null);
  assert.equal(sizeLimitFor('image/svg+xml'), null);
});

test('file names cannot escape the server-chosen path', () => {
  assert.equal(sanitizeFileName('../../etc/passwd'), 'etc_passwd');
  assert.equal(sanitizeFileName('تقرير مهم.pdf'), 'تقرير_مهم.pdf');
  assert.equal(sanitizeFileName('...'), 'file');
  assert.ok(!sanitizeFileName('a/b\\c').includes('/'));
});

test('notification preview privacy', () => {
  const base = { senderName: 'Sara', type: 'text', text: 'secret plan' };
  assert.deepEqual(buildContent({ ...base, preview: 'full' }), { title: 'Sara', body: 'secret plan' });
  assert.deepEqual(buildContent({ ...base, preview: 'senderOnly' }), { title: 'Sara', body: 'New message' });
  const generic = buildContent({ ...base, preview: 'generic' });
  assert.ok(!generic.title.includes('Sara') && !generic.body.includes('secret'));
  assert.equal(buildContent({ ...base, preview: 'full', groupName: 'Team' }).title, 'Sara @ Team');
  assert.equal(buildContent({ ...base, preview: 'full', type: 'voice' }).body, '🎤 Voice message');
});

test('notifications speak the language of the device', () => {
  assert.equal(langOf('ar'), 'ar');
  assert.equal(langOf('ar_EG'), 'ar');
  assert.equal(langOf('en-US'), 'en');
  assert.equal(langOf('arn'), 'en');
  assert.equal(langOf(undefined), 'en');
  const base = { senderName: 'سارة', type: 'voice', lang: langOf('ar-EG') };
  assert.equal(buildContent({ ...base, preview: 'full' }).body, '🎤 رسالة صوتية');
  assert.equal(buildContent({ ...base, preview: 'senderOnly' }).body, 'رسالة جديدة');
  // What a person wrote is never translated.
  assert.equal(buildContent({ ...base, type: 'text', text: 'hello', preview: 'full' }).body, 'hello');
  // An unknown kind from a newer app still announces something.
  assert.equal(buildContent({ ...base, type: 'poll', preview: 'full' }).body, 'رسالة جديدة');
});

test('one failed recipient does not stop the others, and only a few run at once', async () => {
  let running = 0;
  let most = 0;
  const done: number[] = [];
  const failed = await forEachLimited([...Array(25).keys()], 10, async (n) => {
    most = Math.max(most, ++running);
    await new Promise((r) => setTimeout(r, 1));
    running--;
    if (n === 3) throw new Error('one bad read');
    done.push(n);
  });
  assert.equal(failed, 1);
  assert.equal(done.length, 24);
  assert.ok(most > 1 && most <= 10);
  assert.equal(await forEachLimited([], 10, () => Promise.reject(new Error('never'))), 0);
});

test('mute windows', () => {
  const now = Date.parse('2026-12-13T12:00:00Z');
  assert.equal(isMuted({ mutedUntil: '2026-12-14T00:00:00Z' }, now), true);
  assert.equal(isMuted({ mutedUntil: '2026-12-13T11:00:00Z' }, now), false);
  // "Always" is stored as the start of year 9999.
  assert.equal(isMuted({ mutedUntil: '9999-01-01T00:00:00Z' }, now), true);
  assert.equal(isMuted(null, now), false);
});

test('forwarded files must belong to the source message', () => {
  const from = { conversationId: 'c1', messageId: 'm1' };
  const to = { conversationId: 'c2', messageId: 'm2' };
  assert.deepEqual(
    forwardPaths([{ storagePath: 'c1/m1/a.jpg' }, { storagePath: 'c1/m1/b.jpg' }], from, to),
    [['c1/m1/a.jpg', 'c2/m2/a.jpg'], ['c1/m1/b.jpg', 'c2/m2/b.jpg']],
  );
  // Another chat's file, another message's file, nesting, traversal, nothing to copy.
  assert.equal(forwardPaths([{ storagePath: 'c9/m1/a.jpg' }], from, to), null);
  assert.equal(forwardPaths([{ storagePath: 'c1/m7/a.jpg' }], from, to), null);
  assert.equal(forwardPaths([{ storagePath: 'c1/m1/x/a.jpg' }], from, to), null);
  assert.equal(forwardPaths([{ storagePath: 'c1/m1/..' }], from, to), null);
  assert.equal(forwardPaths([{ storagePath: 'c1/m1/' }], from, to), null);
  assert.equal(forwardPaths([], from, to), null);
  assert.equal(forwardPaths(undefined, from, to), null);
});

test('group photos: small images, editors only, old files cleaned', () => {
  assert.equal(groupPhotoExtension('image/jpeg', 1000), 'jpg');
  assert.equal(groupPhotoExtension('image/webp', 5 * 1024 * 1024), 'webp');
  assert.equal(groupPhotoExtension('image/gif', 1000), null);
  assert.equal(groupPhotoExtension('image/png', 5 * 1024 * 1024 + 1), null);
  assert.equal(groupPhotoExtension('image/png', 0), null);

  const group = { type: 'group', permissions: { editInfo: 'admins' } };
  assert.equal(mayEditGroupInfo(group, 'member'), false);
  assert.equal(mayEditGroupInfo(group, 'admin'), true);
  assert.equal(mayEditGroupInfo({ ...group, permissions: { editInfo: 'all' } }, 'member'), true);
  assert.equal(mayEditGroupInfo({ type: 'direct' }, 'owner'), false);

  const now = Date.parse('2026-12-14T10:00:00Z');
  const files = [
    { name: 'old.jpg', created_at: '2026-12-14T09:00:00Z' },
    { name: 'current.jpg', created_at: '2026-12-14T09:00:00Z' },
    { name: 'fresh.jpg', created_at: '2026-12-14T09:59:30Z' },
    { name: '../x.jpg', created_at: '2026-12-14T09:00:00Z' },
    { name: '.emptyFolderPlaceholder', created_at: null },
  ];
  assert.deepEqual(stalePhotoPaths('g1/photo', 'g1/photo/current.jpg', files, now), ['g1/photo/old.jpg']);
  assert.deepEqual(stalePhotoPaths('g1/photo', undefined, files, now), ['g1/photo/old.jpg', 'g1/photo/current.jpg']);
  // Replaced a moment ago: the previous photo is older than the current one, so it goes now.
  const quick = [
    { name: 'prev.jpg', created_at: '2026-12-14T09:59:00Z' },
    { name: 'now.jpg', created_at: '2026-12-14T09:59:50Z' },
  ];
  assert.deepEqual(stalePhotoPaths('g1/photo', 'g1/photo/now.jpg', quick, now), ['g1/photo/prev.jpg']);
});

test('profile photos: owner from path, viewers', () => {
  assert.equal(profilePhotoOwner('profiles/u1/ab-12.jpg'), 'u1');
  assert.equal(profilePhotoOwner('profiles/u1/x/ab.jpg'), null);
  assert.equal(profilePhotoOwner('profiles/../ab.jpg'), null);
  assert.equal(profilePhotoOwner('profiles/u1/ab.gif'), null);
  assert.equal(profilePhotoOwner('g1/photo/ab.jpg'), null);
  const p = 'profiles/u1/ab.jpg';
  assert.ok(mayViewProfilePhoto('u1', 'u1', p, undefined, false));
  assert.ok(mayViewProfilePhoto('u2', 'u1', p, p, false));
  assert.ok(!mayViewProfilePhoto('u2', 'u1', p, p, true));
  assert.ok(!mayViewProfilePhoto('u2', 'u1', p, 'profiles/u1/new.jpg', false));
  assert.deepEqual(
    stalePhotoPaths('profiles/u1', 'profiles/u1/b.jpg', [
      { name: 'a.jpg', created_at: '2026-12-14T09:00:00Z' },
      { name: 'b.jpg', created_at: '2026-12-14T09:30:00Z' },
    ], Date.parse('2026-12-14T10:00:00Z')),
    ['profiles/u1/a.jpg'],
  );
  // Removed a moment after uploading: files older than the removal go; a newer upload stays.
  const now = Date.parse('2026-12-14T10:00:00Z');
  const recent = [
    { name: 'a.jpg', created_at: '2026-12-14T09:59:30Z' },
    { name: 'b.jpg', created_at: '2026-12-14T09:59:55Z' },
  ];
  assert.deepEqual(
    stalePhotoPaths('profiles/u1', undefined, recent, now, undefined, '2026-12-14T09:59:50Z'),
    ['profiles/u1/a.jpg'],
  );
  assert.deepEqual(stalePhotoPaths('profiles/u1', undefined, recent, now), []);
});

test('invite preview: only for the group\'s current code', () => {
  const code = 'Abcdefghij0123456789xy';
  assert.ok(validInviteCode(code));
  assert.ok(!validInviteCode('short'));
  assert.ok(!validInviteCode('Abcdefghij0123456789x/'));
  assert.ok(!validInviteCode(42));
  const conv = { type: 'group', name: 'Trip', memberIds: ['a', 'b'], inviteCode: code, photoPath: 'g1/photo/p.jpg' };
  assert.deepEqual(previewFor(code, { cid: 'g1' }, conv, 'c'), {
    conversationId: 'g1', name: 'Trip', memberCount: 2, photoPath: 'g1/photo/p.jpg', member: false,
  });
  assert.equal(previewFor(code, { cid: 'g1' }, conv, 'a')?.member, true);
  assert.equal(previewFor(code, { cid: 'g1' }, { ...conv, inviteCode: 'Other' }, 'c'), null);
  assert.equal(previewFor(code, { cid: 'g1' }, { ...conv, inviteCode: undefined }, 'c'), null);
  assert.equal(previewFor(code, { cid: 'g1' }, { ...conv, type: 'direct' }, 'c'), null);
  assert.equal(previewFor(code, null, conv, 'c'), null);
});

test('upload urls overwrite only until the message is sent', () => {
  assert.ok(mayUploadFor(null));
  assert.ok(!mayUploadFor({ senderId: 'u1', type: 'image' }));
  assert.ok(!mayUploadFor({}));
});

Deno.test('a mention counts only in a group, and only as a list', () => {
  assert.deepEqual(mentionsOf(true, ['a', 'b']), ['a', 'b']);
  assert.deepEqual(mentionsOf(false, ['a']), []);
  assert.deepEqual(mentionsOf(true, 'abc'), []);
  assert.deepEqual(mentionsOf(true, undefined), []);
});
