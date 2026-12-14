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

/** Group photos: small images only. Returns the file extension, or null if not allowed. */
export const GROUP_PHOTO_MAX = 5 * MB;
export function groupPhotoExtension(contentType: string, size: number): string | null {
  const ext = ({ 'image/jpeg': 'jpg', 'image/png': 'png', 'image/webp': 'webp' } as Record<string, string>)[contentType];
  if (!ext || !Number.isFinite(size) || size <= 0 || size > GROUP_PHOTO_MAX) return null;
  return ext;
}

/** Whether [uid] may change a group's photo: same as editing group info. */
export function mayEditGroupInfo(
  conv: Record<string, unknown>,
  role: unknown,
): boolean {
  if (conv.type !== 'group') return false;
  const perms = (conv.permissions ?? {}) as Record<string, unknown>;
  return perms.editInfo === 'all' || role === 'admin' || role === 'owner';
}

/**
 * Photo files in [folder] (`cid/photo` for a group, `profiles/<uid>` for a user) that can go:
 * every file except the current one. Files older than the current one were replaced and go at
 * once; newer ones (or any, once there is no photo) are kept for [graceMs], as their photo
 * change may not have landed yet. With no current photo, files older than [changedAt] (when the
 * photo was removed) also go at once.
 */
export function stalePhotoPaths(
  folder: string,
  current: unknown,
  files: Array<{ name: string; created_at?: string | null }>,
  now: number,
  graceMs = 2 * 60 * 1000,
  changedAt?: unknown,
): string[] {
  const photos = files
    .filter((f) => /^[A-Za-z0-9-]+\.(jpg|png|webp)$/.test(f.name))
    .map((f) => ({ path: `${folder}/${f.name}`, at: Date.parse(f.created_at ?? '') }))
    .filter((f) => Number.isFinite(f.at));
  const removedAt = current ? NaN : Date.parse(String(changedAt ?? ''));
  const currentAt = photos.find((f) => f.path === current)?.at ??
    (Number.isFinite(removedAt) ? removedAt : -Infinity);
  return photos
    .filter((f) => f.path !== current && (f.at < currentAt || now - f.at > graceMs))
    .map((f) => f.path);
}

/** Profile photos live at `profiles/<uid>/<uuid>.<ext>`; returns the owner's uid, or null. */
export function profilePhotoOwner(path: string): string | null {
  const m = /^profiles\/([A-Za-z0-9]{1,128})\/[A-Za-z0-9-]+\.(jpg|png|webp)$/.exec(path);
  return m ? m[1] : null;
}

/**
 * Whether [viewer] may see [owner]'s profile photo at [path]: always their own; anyone else only
 * the current photo, and not when either of them blocked the other.
 */
export function mayViewProfilePhoto(
  viewer: string,
  owner: string,
  path: string,
  currentPath: unknown,
  blocked: boolean,
): boolean {
  if (viewer === owner) return true;
  return currentPath === path && !blocked;
}

/**
 * Upload URLs overwrite (so a retry after a lost response works), but only while the message
 * does not exist yet: once sent, its files are fixed, so nobody (not even the sender) can swap
 * what others already received.
 */
export function mayUploadFor(existingMessage: Record<string, unknown> | null): boolean {
  return existingMessage === null;
}
