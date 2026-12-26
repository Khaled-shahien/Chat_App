// The Edge Functions and the media bucket on this computer, beside the Firebase emulators.
// See README.md in this folder.
//
//   deno run -A server.ts          start
//   deno run -A server.ts --seed   first fill the emulators with example people and chats
import { dirname, join, normalize } from 'jsr:@std/path@1';
import { seed } from './seed.ts';
import { ROOT } from './supabase.ts';

type Handler = (req: Request) => Response | Promise<Response>;

if (Deno.args.includes('--seed')) await seed();

// Each function starts its own server with `Deno.serve`; here they share one.
const functions: Record<string, Handler> = {};
const serve = Deno.serve;
for (const name of ['media-url', 'notify', 'invite-preview']) {
  // deno-lint-ignore no-explicit-any
  (Deno as any).serve = (handler: Handler) => functions[name] = handler;
  await import(`../../supabase/functions/${name}/index.ts`);
}

serve({ port: 54321, hostname: '0.0.0.0' }, async (req) => {
  const path = decodeURIComponent(new URL(req.url).pathname);
  const name = path.match(/^\/functions\/v1\/([a-z-]+)$/)?.[1];
  if (name && functions[name]) {
    const res = await functions[name](req);
    console.log(name, res.status);
    return res;
  }
  if (path.startsWith('/files/')) {
    const file = normalize(join(ROOT, path.slice('/files/'.length)));
    if (!file.startsWith(ROOT)) return new Response('bad path', { status: 400 });
    if (req.method === 'PUT') {
      await Deno.mkdir(dirname(file), { recursive: true });
      await Deno.writeFile(file, new Uint8Array(await req.arrayBuffer()));
      return new Response('{}');
    }
    try {
      return new Response(await Deno.readFile(file));
    } catch { /* not found below */ }
  }
  return new Response('not found', { status: 404 });
});
