// Pure notification policy, shared by the notify function and its tests.

export type Preview = 'full' | 'senderOnly' | 'generic';

export type Lang = 'en' | 'ar';

const TEXTS = {
  en: {
    title: 'New message',
    body: 'You have a new message',
    kinds: {
      image: '📷 Photo',
      voice: '🎤 Voice message',
      file: '📄 Document',
      location: '📍 Location',
    } as Record<string, string>,
  },
  ar: {
    title: 'رسالة جديدة',
    body: 'وصلتك رسالة جديدة',
    kinds: {
      image: '📷 صورة',
      voice: '🎤 رسالة صوتية',
      file: '📄 مستند',
      location: '📍 موقع',
    } as Record<string, string>,
  },
};

/** The language a device asked for (`locale` in its document); English when unknown. */
export function langOf(locale: unknown): Lang {
  return typeof locale === 'string' && /^ar([_-]|$)/i.test(locale) ? 'ar' : 'en';
}

/**
 * Who a message names. Only in groups: in a direct chat a mention would just be a way around
 * a mute.
 */
export function mentionsOf(isGroup: boolean, stored: unknown): unknown[] {
  return isGroup && Array.isArray(stored) ? stored : [];
}

/** Builds the visible notification text according to the recipient's privacy choice. */
export function buildContent(opts: {
  preview: Preview;
  senderName: string;
  groupName?: string;
  type: string;
  text?: string;
  lang?: Lang;
}): { title: string; body: string } {
  const { preview, senderName, groupName, type, text, lang = 'en' } = opts;
  const words = TEXTS[lang];
  if (preview === 'generic') return { title: words.title, body: words.body };
  const title = groupName ? `${senderName} @ ${groupName}` : senderName;
  if (preview === 'senderOnly') return { title, body: words.title };
  const body = type === 'text' ? (text ?? '').slice(0, 200) : words.kinds[type] ?? words.title;
  return { title, body };
}

/**
 * Runs `task` for every item, at most `limit` at a time, and returns how many failed.
 * One failure never stops the others: a message is announced only once, so whoever is
 * skipped here is never told about it.
 */
export async function forEachLimited<T>(
  items: readonly T[],
  limit: number,
  task: (item: T) => Promise<void>,
): Promise<number> {
  let next = 0;
  let failed = 0;
  const worker = async () => {
    while (next < items.length) {
      const item = items[next++];
      try {
        await task(item);
      } catch {
        failed++;
      }
    }
  };
  await Promise.all(Array.from({ length: Math.min(limit, items.length) }, worker));
  return failed;
}

/** True when the conversation is muted for this member at `now`. */
export function isMuted(member: Record<string, unknown> | null, now: number): boolean {
  const until = member?.mutedUntil;
  return typeof until === 'string' && Date.parse(until) > now;
}
