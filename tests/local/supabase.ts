// The few parts of the Supabase client that the Edge Functions use, kept on this computer:
// files in `.files/`, the log of announced messages in memory, and no rate limit.
import { dirname, fromFileUrl, join } from 'jsr:@std/path@1';

export const ROOT = join(dirname(fromFileUrl(import.meta.url)), '.files');

/** The address of this computer as the app sees it (an Android emulator by default). */
const HOST = Deno.env.get('LOCAL_HOST') ?? '10.0.2.2';
const link = (path: string) =>
  `http://${HOST}:54321/files/${path.split('/').map(encodeURIComponent).join('/')}`;

const ok = <T>(data: T) => ({ data, error: null });
const failed = (message: string) => ({ data: null, error: { message } });
const announced = new Set<string>();

const bucket = {
  createSignedUploadUrl: (path: string, _options?: unknown) =>
    Promise.resolve(ok({ signedUrl: link(path), token: 'local', path })),
  createSignedUrl: async (path: string, _seconds: number) => {
    try {
      await Deno.stat(join(ROOT, path));
      return ok({ signedUrl: link(path) });
    } catch {
      return failed('not found');
    }
  },
  remove: async (paths: string[]) => {
    for (const p of paths) await Deno.remove(join(ROOT, p)).catch(() => {});
    return ok(paths);
  },
  copy: async (from: string, to: string) => {
    try {
      await Deno.mkdir(dirname(join(ROOT, to)), { recursive: true });
      await Deno.copyFile(join(ROOT, from), join(ROOT, to));
      return ok({ path: to });
    } catch {
      return failed('copy failed');
    }
  },
  list: async (folder: string, _options?: unknown) => {
    const files: Array<{ name: string; created_at: string }> = [];
    try {
      for await (const f of Deno.readDir(join(ROOT, folder))) {
        const info = await Deno.stat(join(ROOT, folder, f.name));
        files.push({ name: f.name, created_at: (info.mtime ?? new Date()).toISOString() });
      }
    } catch { /* no folder yet */ }
    return ok(files);
  },
};

export function createClient(..._args: unknown[]) {
  return {
    rpc: (_name: string, _args: unknown) => Promise.resolve(ok(false)),
    from: (_table: string) => ({
      insert: (row: { message_id: string }) => {
        const duplicate = announced.has(row.message_id);
        announced.add(row.message_id);
        return Promise.resolve({ error: duplicate ? { code: '23505', message: 'duplicate' } : null });
      },
    }),
    storage: { from: (_bucket: string) => bucket },
  };
}
