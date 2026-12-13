// Pure notification policy, shared by the notify function and its tests.

export type Preview = 'full' | 'senderOnly' | 'generic';

/** Builds the visible notification text according to the recipient's privacy choice. */
export function buildContent(opts: {
  preview: Preview;
  senderName: string;
  groupName?: string;
  type: string;
  text?: string;
}): { title: string; body: string } {
  const { preview, senderName, groupName, type, text } = opts;
  if (preview === 'generic') return { title: 'New message', body: 'You have a new message' };
  const title = groupName ? `${senderName} @ ${groupName}` : senderName;
  if (preview === 'senderOnly') return { title, body: 'New message' };
  const body = type === 'text'
    ? (text ?? '').slice(0, 200)
    : ({ image: '📷 Photo', voice: '🎤 Voice message', file: '📄 Document', location: '📍 Location' }[
      type
    ] ?? 'New message');
  return { title, body };
}

/** True when the conversation is muted for this member at `now`. */
export function isMuted(member: Record<string, unknown> | null, now: number): boolean {
  const until = member?.mutedUntil;
  return typeof until === 'string' && Date.parse(until) > now;
}
