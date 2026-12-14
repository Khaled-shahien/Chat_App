// Lets a signed-in user who holds a group invite code see that group before joining.
//
// POST /invite-preview  Authorization: Bearer <Firebase ID token>
//   { "code" } -> { "conversationId", "name", "memberCount", "photoUrl" | null, "member" }
//   404 when the code is unknown, was reset or the link was turned off.
// Joining itself is a Firestore write checked by the security rules.
import { createClient } from 'npm:@supabase/supabase-js@2.45.4';
import { getDoc, handle, HttpError, json, verifyFirebaseIdToken } from '../_shared/firebase.ts';
import { previewFor, validInviteCode } from '../_shared/invite_policy.ts';

const supabase = createClient(
  Deno.env.get('SUPABASE_URL') ?? '',
  Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '',
  { auth: { persistSession: false } },
);

const BUCKET = 'chat-media';
const PHOTO_TTL_SECONDS = 10 * 60;

Deno.serve(handle(async (req) => {
  const uid = await verifyFirebaseIdToken(req);
  const { data: limited, error: rlError } = await supabase.rpc('hit_rate_limit', {
    p_uid: uid,
    p_bucket: 'invite-preview',
    p_limit: 20,
  });
  if (!rlError && limited === true) throw new HttpError(429, 'slow down');
  const body = await req.json().catch(() => ({})) as Record<string, unknown>;
  const code = body.code;
  if (!validInviteCode(code)) throw new HttpError(400, 'bad code');

  const invite = await getDoc(`invites/${code}`);
  const cid = typeof invite?.cid === 'string' ? invite.cid : '';
  if (!/^[A-Za-z0-9_-]{1,128}$/.test(cid)) throw new HttpError(404, 'no such invite');
  const preview = previewFor(code, invite, await getDoc(`conversations/${cid}`), uid);
  if (!preview) throw new HttpError(404, 'no such invite');

  let photoUrl: string | null = null;
  if (preview.photoPath) {
    const { data } = await supabase.storage
      .from(BUCKET)
      .createSignedUrl(preview.photoPath, PHOTO_TTL_SECONDS);
    photoUrl = data?.signedUrl ?? null;
  }
  return json(200, {
    conversationId: preview.conversationId,
    name: preview.name,
    memberCount: preview.memberCount,
    photoUrl,
    member: preview.member,
  });
}));
