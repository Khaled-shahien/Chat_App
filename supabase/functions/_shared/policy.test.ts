// Run: node --test --experimental-strip-types supabase/functions/_shared/policy.test.ts
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { forwardPaths, sanitizeFileName, sizeLimitFor } from './media_policy.ts';
import { buildContent, isMuted } from './notify_policy.ts';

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

test('mute windows', () => {
  const now = Date.parse('2026-12-13T12:00:00Z');
  assert.equal(isMuted({ mutedUntil: '2026-12-14T00:00:00Z' }, now), true);
  assert.equal(isMuted({ mutedUntil: '2026-12-13T11:00:00Z' }, now), false);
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
