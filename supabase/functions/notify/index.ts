// Sends FCM pushes for a newly created message. Called by the sender's app after the
// message write commits.
//
// POST /notify  Authorization: Bearer <Firebase ID token>
//   { "conversationId", "messageId" }  ->  { "sent": n, "skipped": n, "failed": n }
//
// Trust: the payload is rebuilt from Firestore server-side. The caller must be the
// message's sender, the message must be recent, and each message is fanned out once.
import { createClient } from 'npm:@supabase/supabase-js@2.45.4';
import {
  deleteDoc,
  getDoc,
  handle,
  HttpError,
  json,
  listDocs,
  requireMembership,
  sendFcm,
  verifyFirebaseIdToken,
} from '../_shared/firebase.ts';
import {
  buildContent,
  forEachLimited,
  isMuted,
  langOf,
  type Preview,
} from '../_shared/notify_policy.ts';

const supabase = createClient(
  Deno.env.get('SUPABASE_URL') ?? '',
  Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '',
  { auth: { persistSession: false } },
);

const MAX_AGE_MS = 10 * 60 * 1000;

/** Recipients handled at the same time: quick for a full group, gentle on the free plan. */
const PARALLEL = 10;

Deno.serve(handle(async (req) => {
  const uid = await verifyFirebaseIdToken(req);
  const body = await req.json().catch(() => ({})) as Record<string, unknown>;
  const conversationId = String(body.conversationId ?? '');
  const messageId = String(body.messageId ?? '');
  if (!/^[A-Za-z0-9_-]{8,64}$/.test(messageId)) throw new HttpError(400, 'bad message id');

  const conv = await requireMembership(conversationId, uid);
  const message = await getDoc(`conversations/${conversationId}/messages/${messageId}`);
  if (!message) throw new HttpError(404, 'message not found');
  if (message.senderId !== uid) throw new HttpError(403, 'not the sender');
  const createdAt = Date.parse(String(message.createdAt ?? ''));
  if (!Number.isFinite(createdAt) || Date.now() - createdAt > MAX_AGE_MS) {
    throw new HttpError(410, 'message too old');
  }

  // Idempotency: the first caller wins; retries become no-ops.
  const { error: logError } = await supabase.from('notification_log').insert({
    message_id: `${conversationId}/${messageId}`,
    conversation_id: conversationId,
    sender_uid: uid,
  });
  if (logError?.code === '23505') return json(200, { sent: 0, skipped: 0, duplicate: true });
  if (logError) throw new Error(`notification_log insert failed: ${logError.message}`);

  const sender = await getDoc(`profiles/${uid}`);
  const senderName = String(sender?.displayName ?? 'Someone');
  const isGroup = conv.type === 'group';
  const groupName = isGroup ? String(conv.name ?? '') : undefined;
  // Only in groups: in a direct chat a mention would just be a way around a mute.
  const mentions = isGroup && Array.isArray(message.mentions) ? message.mentions : [];
  const recipients = ((conv.memberIds ?? []) as string[]).filter((m) => m !== uid);

  let sent = 0;
  let skipped = 0;
  let failedDevices = 0;
  const now = Date.now();

  const failed = await forEachLimited(recipients, PARALLEL, async (recipient) => {
    const [member, settingsDoc, devices, block] = await Promise.all([
      getDoc(`conversations/${conversationId}/members/${recipient}`),
      getDoc(`users/${recipient}`),
      listDocs(`users/${recipient}/devices`),
      getDoc(`blocks/${recipient}_${uid}`),
    ]);
    // Someone who blocked the sender is never pushed their messages, mentions included
    // (in a direct chat the rules already stop the message; this covers shared groups).
    if (block) {
      skipped++;
      return;
    }
    // Mentions break through a mute, as users expect.
    if (isMuted(member, now) && !mentions.includes(recipient)) {
      skipped++;
      return;
    }
    const settings = (settingsDoc?.settings ?? {}) as Record<string, unknown>;
    const preview = (['full', 'senderOnly', 'generic'].includes(String(settings.notificationPreview))
      ? settings.notificationPreview
      : 'full') as Preview;
    // Each phone on its own: one that fails must not silence the person's other phones.
    failedDevices += await forEachLimited(devices, PARALLEL, async ([deviceId, device]) => {
      // `activeConversationId`, which older apps still write, is ignored on purpose: it stays
      // set after a crash. The app itself does not show a push for the chat on screen.
      if (typeof device.fcmToken !== 'string') {
        skipped++;
        return;
      }
      const result = await sendFcm({
        token: device.fcmToken,
        notification: buildContent({
          preview,
          senderName,
          groupName,
          type: String(message.type ?? 'text'),
          text: typeof message.text === 'string' ? message.text : undefined,
          lang: langOf(device.locale),
        }),
        data: { type: 'message', conversationId, messageId },
        android: {
          priority: 'HIGH',
          collapse_key: conversationId,
          notification: {
            channel_id: mentions.includes(recipient) ? 'mentions' : isGroup ? 'groups' : 'messages',
            tag: conversationId,
          },
        },
        apns: { payload: { aps: { 'thread-id': conversationId } } },
      });
      if (result === 'ok') sent++;
      else if (result === 'unregistered') await deleteDoc(`users/${recipient}/devices/${deviceId}`);
      else throw new Error(`FCM: ${result}`);
    });
  });

  return json(200, { sent, skipped, failed: failed + failedDevices });
}));
