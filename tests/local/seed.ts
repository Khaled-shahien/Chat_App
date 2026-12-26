// Example people and chats for the emulators. Everything here is made up and stays on this
// computer. All accounts have the password below.
import { dirname, join } from 'jsr:@std/path@1';
import { DOCUMENTS, OWNER, PROJECT_ID } from './firebase.ts';
import { ROOT } from './supabase.ts';

const PASSWORD = 'local-only';
const AUTH = `http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1/projects/${PROJECT_ID}/accounts`;

const people = [
  { uid: 'mona', name: 'Mona Adel', bio: 'Coffee first' },
  { uid: 'sara', name: 'Sara Ali', bio: 'Designer in Alexandria' },
  { uid: 'omar', name: 'Omar Nabil' },
  { uid: 'layla', name: 'ليلى حسن', bio: 'بحب التصوير والسفر' },
  { uid: 'youssef', name: 'Youssef Hany' },
];

const now = Date.now();
const minutes = (n: number) => new Date(now - n * 60_000);

function encode(v: unknown): Record<string, unknown> {
  if (v === null) return { nullValue: null };
  if (v instanceof Date) return { timestampValue: v.toISOString() };
  if (Array.isArray(v)) return { arrayValue: { values: v.map(encode) } };
  switch (typeof v) {
    case 'string':
      return { stringValue: v };
    case 'boolean':
      return { booleanValue: v };
    case 'number':
      return Number.isInteger(v) ? { integerValue: String(v) } : { doubleValue: v };
    default:
      return { mapValue: { fields: fieldsOf(v as Record<string, unknown>) } };
  }
}
const fieldsOf = (m: Record<string, unknown>) =>
  Object.fromEntries(Object.entries(m).map(([k, v]) => [k, encode(v)]));

async function put(path: string, data: Record<string, unknown>) {
  const res = await fetch(`${DOCUMENTS}/${path}`, {
    method: 'PATCH',
    headers: { ...OWNER, 'content-type': 'application/json' },
    body: JSON.stringify({ fields: fieldsOf(data) }),
  });
  if (!res.ok) throw new Error(`${path}: ${await res.text()}`);
  await res.body?.cancel();
}

type Line = {
  from: string;
  ago: number;
  text?: string;
  type?: string;
  more?: Record<string, unknown>;
  preview?: string;
};

async function chat(
  id: string,
  members: Record<string, string>,
  lines: Line[],
  more: Record<string, unknown> = {},
  states: Record<string, Record<string, unknown>> = {},
) {
  const uids = Object.keys(members);
  let last: Record<string, unknown> | undefined;
  for (const [i, l] of lines.entries()) {
    const type = l.type ?? 'text';
    const createdAt = minutes(l.ago);
    await put(`conversations/${id}/messages/${id.slice(0, 20)}-m${String(i).padStart(3, '0')}`, {
      senderId: l.from,
      type,
      ...(l.text ? { text: l.text } : {}),
      createdAt,
      ...(type === 'system' ? {} : { clientCreatedAt: createdAt }),
      ...l.more,
    });
    last = {
      id: `${id.slice(0, 20)}-m${String(i).padStart(3, '0')}`,
      senderId: l.from,
      type,
      preview: l.preview ?? l.text ?? '',
      createdAt,
    };
  }
  await put(`conversations/${id}`, {
    memberIds: uids.sort(),
    typingKey: `local-typing-key-${id}`.padEnd(24, '0').slice(0, 64),
    createdAt: minutes(60 * 24 * 30),
    createdBy: uids[0],
    ...(last ? { lastMessage: last, lastActivityAt: last.createdAt } : { lastActivityAt: minutes(9999) }),
    ...more,
  });
  for (const uid of uids) {
    await put(`conversations/${id}/members/${uid}`, {
      uid,
      role: members[uid],
      joinedAt: minutes(60 * 24 * 30),
      lastReadAt: minutes(0),
      lastDeliveredAt: minutes(0),
      pinned: false,
      archived: false,
      markedUnread: false,
      ...states[uid],
    });
  }
}

/** A small evening landscape, so that the example photo is nobody's. */
async function drawPhoto(path: string, width: number, height: number) {
  const raw = new Uint8Array((width * 3 + 1) * height);
  const mix = (a: number[], b: number[], t: number) => a.map((x, i) => x + (b[i] - x) * t);
  for (let y = 0; y < height; y++) {
    for (let x = 0; x < width; x++) {
      const t = y / height;
      let c = mix([38, 60, 120], [255, 170, 110], Math.min(1, t * 1.6));
      const sun = Math.hypot(x - width * 0.66, y - height * 0.5) / (height * 0.11);
      if (sun < 1) c = [255, 236, 190];
      const hill = height * (0.66 + 0.09 * Math.sin(x / (width * 0.13)) + 0.04 * Math.sin(x / 31));
      if (y > hill) c = mix([24, 78, 74], [8, 30, 38], (y - hill) / (height - hill + 1));
      raw.set(c.map(Math.round), y * (width * 3 + 1) + 1 + x * 3);
    }
  }
  const crcTable = Array.from({ length: 256 }, (_, n) => {
    for (let k = 0; k < 8; k++) n = n & 1 ? 0xedb88320 ^ (n >>> 1) : n >>> 1;
    return n >>> 0;
  });
  const chunk = (type: string, data: Uint8Array) => {
    const out = new Uint8Array(12 + data.length);
    const view = new DataView(out.buffer);
    view.setUint32(0, data.length);
    out.set(new TextEncoder().encode(type), 4);
    out.set(data, 8);
    let crc = 0xffffffff;
    for (const b of out.subarray(4, 8 + data.length)) crc = crcTable[(crc ^ b) & 255] ^ (crc >>> 8);
    view.setUint32(8 + data.length, (crc ^ 0xffffffff) >>> 0);
    return out;
  };
  const head = new Uint8Array(13);
  new DataView(head.buffer).setUint32(0, width);
  new DataView(head.buffer).setUint32(4, height);
  head.set([8, 2, 0, 0, 0], 8);
  const packed = new Uint8Array(
    await new Response(new Blob([raw]).stream().pipeThrough(new CompressionStream('deflate'))).arrayBuffer(),
  );
  const parts = [
    new Uint8Array([137, 80, 78, 71, 13, 10, 26, 10]),
    chunk('IHDR', head),
    chunk('IDAT', packed),
    chunk('IEND', new Uint8Array()),
  ];
  const file = join(ROOT, path);
  await Deno.mkdir(dirname(file), { recursive: true });
  await Deno.writeFile(file, new Uint8Array(await new Blob(parts).arrayBuffer()));
  return (await Deno.stat(file)).size;
}

export async function seed() {
  // Only the emulators answer these two; a real project has no such addresses.
  await (await fetch(DOCUMENTS.replace('/v1/', '/emulator/v1/'), { method: 'DELETE' })).body?.cancel();
  await (await fetch(
    `http://127.0.0.1:9099/emulator/v1/projects/${PROJECT_ID}/accounts`,
    { method: 'DELETE' },
  )).body?.cancel();

  for (const p of people) {
    const res = await fetch(AUTH, {
      method: 'POST',
      headers: { ...OWNER, 'content-type': 'application/json' },
      body: JSON.stringify({ localId: p.uid, email: `${p.uid}@example.test`, password: PASSWORD }),
    });
    if (!res.ok) throw new Error(await res.text());
    await res.body?.cancel();
    await put(`users/${p.uid}`, { createdAt: minutes(60 * 24 * 40), settings: { readReceipts: true } });
    await put(`usernames/${p.uid}`, { uid: p.uid });
    await put(`profiles/${p.uid}`, {
      displayName: p.name,
      username: p.uid,
      usernameLower: p.uid,
      searchName: p.name.toLowerCase(),
      ...(p.bio ? { bio: p.bio } : {}),
      updatedAt: minutes(60 * 24 * 40),
    });
  }

  const direct = 'd_mona_sara';
  const photo = `${direct}/${direct.slice(0, 20)}-m004/evening.png`;
  const size = await drawPhoto(photo, 960, 640);
  await chat(direct, { mona: 'member', sara: 'member' }, [
    { from: 'sara', ago: 60 * 26, text: 'Hi Mona! Are we still meeting on Friday?' },
    { from: 'mona', ago: 60 * 25, text: 'Yes! Six o’clock at the usual place 😊' },
    { from: 'sara', ago: 95, text: 'I found the address of the new café: https://example.com/cafe' },
    {
      from: 'mona',
      ago: 90,
      text: 'Perfect, thank you',
      more: {
        reactions: { sara: '❤️' },
        replyTo: {
          messageId: `${direct.slice(0, 20)}-m002`,
          senderId: 'sara',
          preview: 'I found the address of the new café: https://example.com/cafe',
        },
      },
    },
    {
      from: 'sara',
      ago: 12,
      type: 'image',
      text: 'The view from there',
      preview: '📷 The view from there',
      more: { attachments: [{ storagePath: photo, mime: 'image/png', size, width: 960, height: 640 }] },
    },
    { from: 'sara', ago: 11, text: 'You will love it' },
  ], { type: 'direct' }, { mona: { lastReadAt: minutes(60), pinned: true } });

  const group = 'local-group-weekend';
  await chat(group, { mona: 'owner', sara: 'admin', omar: 'member', layla: 'member' }, [
    { from: 'mona', ago: 60 * 50, type: 'system', more: { event: { action: 'add', target: 'layla' } } },
    { from: 'omar', ago: 60 * 5, text: 'I can drive on Saturday, there is room for three' },
    { from: 'layla', ago: 60 * 4, text: 'أنا معاكم، هجيب الكاميرا 📷' },
    { from: 'mona', ago: 60 * 3, text: 'Great. We leave at seven, please be on time' },
    { from: 'sara', ago: 40, type: 'location', preview: '📍 Location', more: { location: { lat: 31.2001, lng: 29.9187, accuracy: 12 } } },
    { from: 'omar', ago: 38, text: 'See you there' },
  ], {
    type: 'group',
    name: 'Weekend trip',
    description: 'Alexandria, two days',
    ownerId: 'mona',
    permissions: { send: 'all', addMembers: 'admins', editInfo: 'admins' },
  }, { mona: { lastReadAt: minutes(60) } });

  await chat('d_layla_mona', { mona: 'member', layla: 'member' }, [
    { from: 'layla', ago: 60 * 30, text: 'مساء الخير يا منى، وصلتي؟' },
    { from: 'mona', ago: 60 * 29, text: 'أيوه الحمد لله، الطريق كان زحمة جدًا' },
    { from: 'layla', ago: 60 * 28, text: 'حمد لله على السلامة ❤️' },
  ], { type: 'direct' });
  await chat('d_mona_omar', { mona: 'member', omar: 'member' }, [
    { from: 'mona', ago: 60 * 75, text: 'Did you get the tickets?' },
    { from: 'omar', ago: 60 * 74, text: 'Yes, all four' },
  ], { type: 'direct' }, { mona: { mutedUntil: new Date('9999-01-01T00:00:00Z') } });

  // `--many` adds enough groups to page the chat list.
  if (Deno.args.includes('--many')) {
    for (let i = 1; i <= 70; i++) {
      await chat(`local-group-${String(i).padStart(3, '0')}`, { mona: 'owner', omar: 'member' }, [
        { from: 'omar', ago: 60 * 100 + i * 10, text: `Message ${i}` },
      ], {
        type: 'group',
        name: `Group ${i}`,
        ownerId: 'mona',
        permissions: { send: 'all', addMembers: 'admins', editInfo: 'admins' },
      });
    }
  }
  console.log(`seeded: ${people.map((p) => `${p.uid}@example.test`).join(', ')}`);
}
