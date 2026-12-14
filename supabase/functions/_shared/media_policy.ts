// Pure media upload policy, shared by the media-url function and its tests.

const MB = 1024 * 1024;

/** Per-category limits, mirrored from the bucket's MIME allow-list. */
export function sizeLimitFor(contentType: string): number | null {
  if (/^image\/(jpeg|png|webp|heic|gif)$/.test(contentType)) return 15 * MB;
  if (/^audio\/(aac|mp4|m4a|mpeg|ogg|opus|webm)$/.test(contentType)) return 10 * MB;
  if (
    /^application\/(pdf|zip|msword|vnd\.openxmlformats-officedocument\.[a-z.]+)$/.test(contentType) ||
    contentType === 'text/plain'
  ) return 50 * MB;
  return null;
}

/** Keeps a safe, short file name; the path itself is server-chosen. */
export function sanitizeFileName(name: string): string {
  const cleaned = name.normalize('NFKC').replace(/[^\p{L}\p{N}._-]+/gu, '_').slice(-80);
  return cleaned.replace(/\.{2,}/g, '.').replace(/^[._]+/, '') || 'file';
}

/**
 * Source and destination paths for forwarding a message's files into another chat, in the
 * message's order. Every file must sit under the source message's own folder (`cid/mid/name`),
 * where the upload put it; null otherwise, so a message cannot point at another chat's files.
 */
export function forwardPaths(
  attachments: unknown,
  from: { conversationId: string; messageId: string },
  to: { conversationId: string; messageId: string },
): Array<[string, string]> | null {
  if (!Array.isArray(attachments) || attachments.length === 0 || attachments.length > 10) {
    return null;
  }
  const prefix = `${from.conversationId}/${from.messageId}/`;
  const out: Array<[string, string]> = [];
  for (const a of attachments) {
    const path = (a as { storagePath?: unknown } | null)?.storagePath;
    if (typeof path !== 'string' || !path.startsWith(prefix)) return null;
    const name = path.slice(prefix.length);
    if (name === '' || name.includes('/') || name.includes('..')) return null;
    out.push([path, `${to.conversationId}/${to.messageId}/${name}`]);
  }
  return out;
}
