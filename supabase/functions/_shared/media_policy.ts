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
