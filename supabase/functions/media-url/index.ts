// Issues short-lived signed URLs for chat media in the private `chat-media` bucket.
//
// POST /media-url  Authorization: Bearer <Firebase ID token>
//   { "action": "upload", "conversationId", "messageId", "fileName", "contentType", "size" }
//     -> { "path", "uploadUrl", "token" }
//   { "action": "download", "path" }
//     -> { "url", "expiresIn" }      (410 once the message was deleted for everyone)
//   { "action": "delete", "path" }
//     -> { "deleted": true }         (sender only, after the message was deleted for everyone)
//   { "action": "forward", "from": { conversationId, messageId }, "to": { conversationId, messageId } }
//     -> { "paths": [...] }          (copies of the message's files for a forwarded message, in order;
//                                     the caller must be a member of both chats)
//   { "action": "group-photo", "conversationId", "contentType", "size" }
//     -> { "path", "uploadUrl", "token" }  (cid/photo/<uuid>.<ext>; caller may edit group info)
//   { "action": "group-photo-cleanup", "conversationId" }
//     -> { "removed": n }            (deletes the group's photo files other than the current one)
//   { "action": "profile-photo", "contentType", "size" }
//     -> { "path", "uploadUrl", "token" }  (profiles/<caller uid>/<uuid>.<ext>)
//   { "action": "profile-photo-cleanup" }
//     -> { "removed": n }            (deletes the caller's photo files other than the current one)
//   Downloading `profiles/<uid>/<file>`: the owner, or any signed-in user for the current photo
//   unless either of the two blocked the other.
import { createClient } from 'npm:@supabase/supabase-js@2.45.4';
import {
  getDoc,
  handle,
  HttpError,
  json,
  requireMembership,
  verifyFirebaseIdToken,
} from '../_shared/firebase.ts';
import {
  forwardPaths,
  groupPhotoExtension,
  mayEditGroupInfo,
  mayUploadFor,
  mayViewProfilePhoto,
  profilePhotoOwner,
  sanitizeFileName,
  sizeLimitFor,
  stalePhotoPaths,
} from '../_shared/media_policy.ts';

const supabase = createClient(
  Deno.env.get('SUPABASE_URL') ?? '',
  Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '',
  { auth: { persistSession: false } },
);

const BUCKET = 'chat-media';
const DOWNLOAD_TTL_SECONDS = 60 * 60;

async function rateLimited(uid: string): Promise<boolean> {
  const { data, error } = await supabase.rpc('hit_rate_limit', {
    p_uid: uid,
    p_bucket: 'media-url',
    p_limit: 60,
  });
  return !error && data === true;
}

Deno.serve(handle(async (req) => {
  const uid = await verifyFirebaseIdToken(req);
  if (await rateLimited(uid)) throw new HttpError(429, 'slow down');
  const body = await req.json().catch(() => ({})) as Record<string, unknown>;

  if (body.action === 'upload') {
    const conversationId = String(body.conversationId ?? '');
    const messageId = String(body.messageId ?? '');
    const contentType = String(body.contentType ?? '');
    const size = Number(body.size ?? 0);
    if (!/^[A-Za-z0-9_-]{8,64}$/.test(messageId)) throw new HttpError(400, 'bad message id');
    const limit = sizeLimitFor(contentType);
    if (limit === null) throw new HttpError(415, 'unsupported type');
    if (!Number.isFinite(size) || size <= 0 || size > limit) throw new HttpError(413, 'too large');
    await requireMembership(conversationId, uid);
    if (!mayUploadFor(await getDoc(`conversations/${conversationId}/messages/${messageId}`))) {
      throw new HttpError(409, 'message already sent');
    }

    const path = `${conversationId}/${messageId}/${sanitizeFileName(String(body.fileName ?? 'file'))}`;
    const { data, error } = await supabase.storage.from(BUCKET).createSignedUploadUrl(path, {
      upsert: true,
    });
    if (error || !data) throw new HttpError(409, 'cannot create upload url');
    return json(200, { path, uploadUrl: data.signedUrl, token: data.token });
  }

  if (body.action === 'download' || body.action === 'delete') {
    const path = String(body.path ?? '');
    if (path.startsWith('profiles/')) {
      const owner = profilePhotoOwner(path);
      if (!owner) throw new HttpError(400, 'bad path');
      if (body.action === 'delete') throw new HttpError(403, 'not a message file');
      const [profile, blockA, blockB] = await Promise.all([
        getDoc(`profiles/${owner}`),
        owner === uid ? null : getDoc(`blocks/${owner}_${uid}`),
        owner === uid ? null : getDoc(`blocks/${uid}_${owner}`),
      ]);
      if (!mayViewProfilePhoto(uid, owner, path, profile?.photoPath, !!(blockA || blockB))) {
        throw new HttpError(403, 'not visible');
      }
      const { data, error } = await supabase.storage
        .from(BUCKET)
        .createSignedUrl(path, DOWNLOAD_TTL_SECONDS);
      if (error || !data) throw new HttpError(404, 'not found');
      return json(200, { url: data.signedUrl, expiresIn: DOWNLOAD_TTL_SECONDS });
    }
    const [conversationId = '', messageId = ''] = path.split('/');
    if (path.includes('..') || path.split('/').length !== 3) throw new HttpError(400, 'bad path');
    await requireMembership(conversationId, uid);
    // Group photos (`cid/photo/<file>`): any member may view; none deleted here.
    if (messageId === 'photo') {
      if (body.action === 'delete') throw new HttpError(403, 'not a message file');
      const { data, error } = await supabase.storage
        .from(BUCKET)
        .createSignedUrl(path, DOWNLOAD_TTL_SECONDS);
      if (error || !data) throw new HttpError(404, 'not found');
      return json(200, { url: data.signedUrl, expiresIn: DOWNLOAD_TTL_SECONDS });
    }
    // The path's middle segment is the message id it was uploaded for.
    const message = await getDoc(`conversations/${conversationId}/messages/${messageId}`);
    const deleted = message?.deletedForEveryone === true;

    if (body.action === 'delete') {
      if (!message || message.senderId !== uid) throw new HttpError(403, 'not the sender');
      if (!deleted) throw new HttpError(409, 'message not deleted');
      const { error } = await supabase.storage.from(BUCKET).remove([path]);
      if (error) throw new HttpError(502, 'storage delete failed');
      return json(200, { deleted: true });
    }

    if (deleted) throw new HttpError(410, 'deleted');
    const { data, error } = await supabase.storage
      .from(BUCKET)
      .createSignedUrl(path, DOWNLOAD_TTL_SECONDS);
    if (error || !data) throw new HttpError(404, 'not found');
    return json(200, { url: data.signedUrl, expiresIn: DOWNLOAD_TTL_SECONDS });
  }

  if (body.action === 'forward') {
    const from = body.from as Record<string, unknown> | undefined;
    const to = body.to as Record<string, unknown> | undefined;
    const src = {
      conversationId: String(from?.conversationId ?? ''),
      messageId: String(from?.messageId ?? ''),
    };
    const dest = {
      conversationId: String(to?.conversationId ?? ''),
      messageId: String(to?.messageId ?? ''),
    };
    const idPattern = /^[A-Za-z0-9_-]{8,64}$/;
    if (!idPattern.test(src.messageId) || !idPattern.test(dest.messageId)) {
      throw new HttpError(400, 'bad message id');
    }
    await requireMembership(src.conversationId, uid);
    await requireMembership(dest.conversationId, uid);
    const message = await getDoc(`conversations/${src.conversationId}/messages/${src.messageId}`);
    if (!message) throw new HttpError(404, 'not found');
    if (message.deletedForEveryone === true) throw new HttpError(410, 'deleted');
    const pairs = forwardPaths(message.attachments, src, dest);
    if (!pairs) throw new HttpError(400, 'nothing to forward');

    const copied: string[] = [];
    for (const [fromPath, toPath] of pairs) {
      const { error } = await supabase.storage.from(BUCKET).copy(fromPath, toPath);
      if (error) {
        // Leave nothing half-copied behind.
        if (copied.length) await supabase.storage.from(BUCKET).remove(copied);
        throw new HttpError(502, 'storage copy failed');
      }
      copied.push(toPath);
    }
    return json(200, { paths: copied });
  }

  if (body.action === 'group-photo') {
    const conversationId = String(body.conversationId ?? '');
    const ext = groupPhotoExtension(String(body.contentType ?? ''), Number(body.size ?? 0));
    if (!ext) throw new HttpError(415, 'unsupported photo');
    const conv = await requireMembership(conversationId, uid);
    const me = await getDoc(`conversations/${conversationId}/members/${uid}`);
    if (!mayEditGroupInfo(conv, me?.role)) throw new HttpError(403, 'cannot edit group info');
    const path = `${conversationId}/photo/${crypto.randomUUID()}.${ext}`;
    const { data, error } = await supabase.storage.from(BUCKET).createSignedUploadUrl(path);
    if (error || !data) throw new HttpError(409, 'cannot create upload url');
    return json(200, { path, uploadUrl: data.signedUrl, token: data.token });
  }

  if (body.action === 'group-photo-cleanup') {
    const conversationId = String(body.conversationId ?? '');
    const conv = await requireMembership(conversationId, uid);
    if (conv.type !== 'group') throw new HttpError(400, 'not a group');
    const { data, error } = await supabase.storage
      .from(BUCKET)
      .list(`${conversationId}/photo`, { limit: 100 });
    if (error) throw new HttpError(502, 'storage list failed');
    const stale = stalePhotoPaths(`${conversationId}/photo`, conv.photoPath, data ?? [], Date.now());
    if (stale.length) {
      const { error: rmError } = await supabase.storage.from(BUCKET).remove(stale);
      if (rmError) throw new HttpError(502, 'storage delete failed');
    }
    return json(200, { removed: stale.length });
  }

  if (body.action === 'profile-photo') {
    const ext = groupPhotoExtension(String(body.contentType ?? ''), Number(body.size ?? 0));
    if (!ext) throw new HttpError(415, 'unsupported photo');
    const path = `profiles/${uid}/${crypto.randomUUID()}.${ext}`;
    const { data, error } = await supabase.storage.from(BUCKET).createSignedUploadUrl(path);
    if (error || !data) throw new HttpError(409, 'cannot create upload url');
    return json(200, { path, uploadUrl: data.signedUrl, token: data.token });
  }

  if (body.action === 'profile-photo-cleanup') {
    const folder = `profiles/${uid}`;
    const [profile, listed] = await Promise.all([
      getDoc(`profiles/${uid}`),
      supabase.storage.from(BUCKET).list(folder, { limit: 100 }),
    ]);
    if (listed.error) throw new HttpError(502, 'storage list failed');
    const stale = stalePhotoPaths(
      folder,
      profile?.photoPath,
      listed.data ?? [],
      Date.now(),
      undefined,
      profile?.updatedAt,
    );
    if (stale.length) {
      const { error: rmError } = await supabase.storage.from(BUCKET).remove(stale);
      if (rmError) throw new HttpError(502, 'storage delete failed');
    }
    return json(200, { removed: stale.length });
  }

  throw new HttpError(400, 'unknown action');
}));
