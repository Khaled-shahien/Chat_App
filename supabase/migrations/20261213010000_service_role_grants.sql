-- This project does not grant Data API roles access to new public tables by default.
-- Edge Functions use the service role; anon/authenticated keep no access (RLS has no policies).
grant select, insert, delete on public.notification_log to service_role;
grant select, insert, update, delete on public.rate_limits to service_role;
