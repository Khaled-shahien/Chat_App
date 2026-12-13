-- Private bucket for chat media. Objects are only reachable through signed URLs that the
-- media-url Edge Function issues after checking Firebase membership.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'chat-media',
  'chat-media',
  false,
  52428800, -- 50 MB hard ceiling; per-type limits are enforced in the function
  array[
    'image/jpeg', 'image/png', 'image/webp', 'image/heic', 'image/gif',
    'audio/aac', 'audio/mp4', 'audio/m4a', 'audio/mpeg', 'audio/ogg', 'audio/opus', 'audio/webm',
    'application/pdf', 'application/zip', 'text/plain',
    'application/msword',
    'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
    'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    'application/vnd.openxmlformats-officedocument.presentationml.presentation'
  ]
)
on conflict (id) do nothing;

-- Idempotency for push: one row per message that has been fanned out.
create table if not exists public.notification_log (
  message_id text primary key,
  conversation_id text not null,
  sender_uid text not null,
  sent_at timestamptz not null default now()
);
alter table public.notification_log enable row level security;
-- No policies: only the service role (Edge Functions) touches this table.

-- Per-user request counters for simple rate limiting in Edge Functions.
create table if not exists public.rate_limits (
  uid text not null,
  bucket text not null,
  window_start timestamptz not null,
  count integer not null default 0,
  primary key (uid, bucket, window_start)
);
alter table public.rate_limits enable row level security;

create or replace function public.hit_rate_limit(p_uid text, p_bucket text, p_limit integer)
returns boolean
language plpgsql
security definer
set search_path = public
as $$
declare
  w timestamptz := date_trunc('minute', now());
  c integer;
begin
  insert into rate_limits (uid, bucket, window_start, count)
  values (p_uid, p_bucket, w, 1)
  on conflict (uid, bucket, window_start) do update set count = rate_limits.count + 1
  returning count into c;
  delete from rate_limits where window_start < now() - interval '10 minutes';
  return c > p_limit;
end;
$$;
revoke all on function public.hit_rate_limit(text, text, integer) from public, anon, authenticated;
