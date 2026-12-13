// Firebase access from Supabase Edge Functions (Deno).
//
// - Verifies Firebase Auth ID tokens against Google's public keys.
// - Obtains OAuth access tokens for the Firebase service account (kept only in the
//   FIREBASE_SERVICE_ACCOUNT secret) and calls Firestore REST and FCM HTTP v1.
import {
  createRemoteJWKSet,
  importPKCS8,
  jwtVerify,
  SignJWT,
} from 'npm:jose@5.9.6';

const PROJECT_ID = Deno.env.get('FIREBASE_PROJECT_ID') ?? '';

const firebaseJwks = createRemoteJWKSet(
  new URL(
    'https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com',
  ),
);

export class HttpError extends Error {
  constructor(readonly status: number, message: string) {
    super(message);
  }
}

/** Returns the caller's Firebase uid or throws 401. */
export async function verifyFirebaseIdToken(req: Request): Promise<string> {
  const header = req.headers.get('authorization') ?? '';
  const token = header.startsWith('Bearer ') ? header.slice(7) : '';
  if (!token) throw new HttpError(401, 'missing bearer token');
  try {
    const { payload } = await jwtVerify(token, firebaseJwks, {
      issuer: `https://securetoken.google.com/${PROJECT_ID}`,
      audience: PROJECT_ID,
      algorithms: ['RS256'],
    });
    if (typeof payload.sub !== 'string' || payload.sub.length === 0) {
      throw new Error('no subject');
    }
    return payload.sub;
  } catch {
    throw new HttpError(401, 'invalid token');
  }
}

// ---------- service account access token ----------

interface ServiceAccount {
  client_email: string;
  private_key: string;
}

let cached: { token: string; expiresAt: number } | undefined;

async function accessToken(): Promise<string> {
  if (cached && cached.expiresAt > Date.now() + 60_000) return cached.token;
  const sa = JSON.parse(Deno.env.get('FIREBASE_SERVICE_ACCOUNT') ?? '{}') as ServiceAccount;
  if (!sa.client_email || !sa.private_key) throw new HttpError(500, 'server not configured');
  const key = await importPKCS8(sa.private_key, 'RS256');
  const now = Math.floor(Date.now() / 1000);
  const assertion = await new SignJWT({
    scope: [
      'https://www.googleapis.com/auth/datastore',
      'https://www.googleapis.com/auth/firebase.messaging',
    ].join(' '),
  })
    .setProtectedHeader({ alg: 'RS256', typ: 'JWT' })
    .setIssuer(sa.client_email)
    .setAudience('https://oauth2.googleapis.com/token')
    .setIssuedAt(now)
    .setExpirationTime(now + 3600)
    .sign(key);
  const res = await fetch('https://oauth2.googleapis.com/token', {
    method: 'POST',
    headers: { 'content-type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
      assertion,
    }),
  });
  if (!res.ok) throw new HttpError(502, 'token exchange failed');
  const json = await res.json() as { access_token: string; expires_in: number };
  cached = { token: json.access_token, expiresAt: Date.now() + json.expires_in * 1000 };
  return cached.token;
}

// ---------- Firestore REST ----------

const FS_BASE = () =>
  `https://firestore.googleapis.com/v1/projects/${PROJECT_ID}/databases/(default)/documents`;

type FsValue = Record<string, unknown>;

/** Converts a Firestore REST value into plain JSON. Timestamps become ISO strings. */
export function decodeValue(v: FsValue): unknown {
  if ('nullValue' in v) return null;
  if ('stringValue' in v) return v.stringValue;
  if ('booleanValue' in v) return v.booleanValue;
  if ('integerValue' in v) return Number(v.integerValue);
  if ('doubleValue' in v) return v.doubleValue;
  if ('timestampValue' in v) return v.timestampValue;
  if ('referenceValue' in v) return v.referenceValue;
  if ('arrayValue' in v) {
    const values = (v.arrayValue as { values?: FsValue[] }).values ?? [];
    return values.map(decodeValue);
  }
  if ('mapValue' in v) {
    return decodeFields((v.mapValue as { fields?: Record<string, FsValue> }).fields ?? {});
  }
  return undefined;
}

export function decodeFields(fields: Record<string, FsValue>): Record<string, unknown> {
  return Object.fromEntries(Object.entries(fields).map(([k, v]) => [k, decodeValue(v)]));
}

/** Reads one document; null when it does not exist. */
export async function getDoc(path: string): Promise<Record<string, unknown> | null> {
  const res = await fetch(`${FS_BASE()}/${path}`, {
    headers: { authorization: `Bearer ${await accessToken()}` },
  });
  if (res.status === 404) return null;
  if (!res.ok) throw new HttpError(502, `firestore read failed (${res.status})`);
  const json = await res.json() as { fields?: Record<string, FsValue> };
  return decodeFields(json.fields ?? {});
}

/** Lists a (small) subcollection, returning [docId, data] pairs. */
export async function listDocs(
  path: string,
): Promise<Array<[string, Record<string, unknown>]>> {
  const res = await fetch(`${FS_BASE()}/${path}?pageSize=50`, {
    headers: { authorization: `Bearer ${await accessToken()}` },
  });
  if (!res.ok) throw new HttpError(502, `firestore list failed (${res.status})`);
  const json = await res.json() as {
    documents?: Array<{ name: string; fields?: Record<string, FsValue> }>;
  };
  return (json.documents ?? []).map((d) => [
    d.name.split('/').pop() ?? '',
    decodeFields(d.fields ?? {}),
  ]);
}

export async function deleteDoc(path: string): Promise<void> {
  await fetch(`${FS_BASE()}/${path}`, {
    method: 'DELETE',
    headers: { authorization: `Bearer ${await accessToken()}` },
  });
}

// ---------- FCM HTTP v1 ----------

export type FcmResult = 'ok' | 'unregistered' | 'error';

export async function sendFcm(message: Record<string, unknown>): Promise<FcmResult> {
  const res = await fetch(
    `https://fcm.googleapis.com/v1/projects/${PROJECT_ID}/messages:send`,
    {
      method: 'POST',
      headers: {
        authorization: `Bearer ${await accessToken()}`,
        'content-type': 'application/json',
      },
      body: JSON.stringify({ message }),
    },
  );
  if (res.ok) return 'ok';
  const body = await res.text();
  if (res.status === 404 || body.includes('UNREGISTERED')) return 'unregistered';
  return 'error';
}

// ---------- shared checks ----------

/** Loads the conversation and asserts the uid is a member. */
export async function requireMembership(
  conversationId: string,
  uid: string,
): Promise<Record<string, unknown>> {
  if (!/^[A-Za-z0-9_-]{1,128}$/.test(conversationId)) {
    throw new HttpError(400, 'bad conversation id');
  }
  const conv = await getDoc(`conversations/${conversationId}`);
  const members = (conv?.memberIds ?? []) as string[];
  if (!conv || !members.includes(uid)) throw new HttpError(403, 'not a member');
  return conv;
}

export function json(status: number, body: unknown): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { 'content-type': 'application/json' },
  });
}

export function handle(fn: (req: Request) => Promise<Response>) {
  return async (req: Request): Promise<Response> => {
    if (req.method !== 'POST') return json(405, { error: 'method not allowed' });
    try {
      return await fn(req);
    } catch (e) {
      if (e instanceof HttpError) return json(e.status, { error: e.message });
      console.error('unhandled', e instanceof Error ? e.message : 'unknown');
      return json(500, { error: 'internal' });
    }
  };
}
