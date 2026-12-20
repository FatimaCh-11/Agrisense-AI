-- The diagnose-crop Edge Function uses service_role only for its server-owned
-- records. Farmer/profile/crop/knowledge reads use the caller JWT and RLS.
-- These grants repair deployments where service_role table privileges were
-- removed, while keeping end-user access governed by existing policies.
grant usage on schema public to service_role;

grant select on public.profiles to service_role;
grant select, insert, update on public.weather_cache to service_role;
grant select, insert on public.diagnoses to service_role;
grant select, insert, update, delete on public.diagnosis_progress to service_role;
grant insert on public.audit_logs to service_role;
