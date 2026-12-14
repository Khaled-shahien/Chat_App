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
import { createClient } from 'npm:@supabase/supabase-js@2.45.4';
import {
  getDoc,
  handle,
  HttpError,
  json,
  requireMembership,
  verifyFirebaseIdToken,
} from '../_shared/firebase.ts';
import { forwardPaths, sanitizeFileName, sizeLimitFor } from '../_shared/media_policy.ts';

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

    const path = `${conversationId}/${messageId}/${sanitizeFileName(String(body.fileName ?? 'file'))}`;
    const { data, error } = await supabase.storage.from(BUCKET).createSignedUploadUrl(path);
    if (error || !data) throw new HttpError(409, 'cannot create upload url');
    return json(200, { path, uploadUrl: data.signedUrl, token: data.token });
  }

  if (body.action === 'download' || body.action === 'delete') {
    const path = String(body.path ?? '');
    const [conversationId = '', messageId = ''] = path.split('/');
    if (path.includes('..') || path.split('/').length !== 3) throw new HttpError(400, 'bad path');
    await requireMembership(conversationId, uid);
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

  throw new HttpError(400, 'unknown action');
}));
