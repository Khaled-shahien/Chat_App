// Stands in for `_shared/firebase.ts` on this computer: the same functions, answered by the
// Firebase emulators. Emulator tokens carry no signature, so this file must never be deployed;
// it lives outside `supabase/functions` for that reason.
import { decodeFields, handle, HttpError, json } from '../../supabase/functions/_shared/firebase.ts';

export { handle, HttpError, json };

export const PROJECT_ID = 'khaledshahien-chat-dev';
export const DOCUMENTS =
  `http://127.0.0.1:8080/v1/projects/${PROJECT_ID}/databases/(default)/documents`;
export const OWNER = { authorization: 'Bearer owner' };

type Fields = Parameters<typeof decodeFields>[0];

export function verifyFirebaseIdToken(req: Request): Promise<string> {
  const token = (req.headers.get('authorization') ?? '').replace(/^Bearer /, '');
  try {
    const payload = token.split('.')[1].replaceAll('-', '+').replaceAll('_', '/');
    const sub = JSON.parse(atob(payload)).sub;
    if (typeof sub === 'string' && sub) return Promise.resolve(sub);
  } catch { /* refused below */ }
  return Promise.reject(new HttpError(401, 'invalid token'));
}

export async function getDoc(path: string): Promise<Record<string, unknown> | null> {
  const res = await fetch(`${DOCUMENTS}/${path}`, { headers: OWNER });
  const body = await res.json();
  if (res.status === 404) return null;
  if (!res.ok) throw new HttpError(502, `firestore read failed (${res.status})`);
  return decodeFields((body.fields ?? {}) as Fields);
}

export async function listDocs(path: string): Promise<Array<[string, Record<string, unknown>]>> {
  const res = await fetch(`${DOCUMENTS}/${path}?pageSize=50`, { headers: OWNER });
  const body = await res.json() as { documents?: Array<{ name: string; fields?: Fields }> };
  return (body.documents ?? []).map((d) => [d.name.split('/').pop() ?? '', decodeFields(d.fields ?? {})]);
}

export async function deleteDoc(path: string): Promise<void> {
  await (await fetch(`${DOCUMENTS}/${path}`, { method: 'DELETE', headers: OWNER })).body?.cancel();
}

/** Prints the push instead of sending it. */
export function sendFcm(message: Record<string, unknown>): Promise<'ok'> {
  console.log('push', JSON.stringify(message));
  return Promise.resolve('ok');
}

export async function requireMembership(
  conversationId: string,
  uid: string,
): Promise<Record<string, unknown>> {
  if (!/^[A-Za-z0-9_-]{1,128}$/.test(conversationId)) throw new HttpError(400, 'bad conversation id');
  const conv = await getDoc(`conversations/${conversationId}`);
  if (!conv || !((conv.memberIds ?? []) as string[]).includes(uid)) throw new HttpError(403, 'not a member');
  return conv;
}
