-- The request-expert-review Edge Function moves an owned diagnosis to the
-- expert queue. The status trigger creates notifications for expert profiles.
-- Keep these writes server-only; service_role bypasses RLS and authenticated
-- users retain their existing policies and grants.
grant select, update on public.diagnoses to service_role;
grant insert on public.notifications to service_role;
