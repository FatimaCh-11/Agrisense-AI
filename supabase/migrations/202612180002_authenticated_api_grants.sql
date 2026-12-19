-- Supabase REST requests need SQL privileges in addition to RLS policies.
-- Keep access limited to authenticated users; RLS continues to enforce ownership.
grant usage on schema public to authenticated;

grant select, update on public.profiles to authenticated;
grant select, insert, update, delete on public.farms, public.crops to authenticated;
grant select, insert, update, delete on public.diseases_kb to authenticated;
grant select on public.diagnoses to authenticated;
grant select, insert, update, delete on public.expert_assignments to authenticated;
grant select, insert, update on public.expert_reviews to authenticated;
grant select, insert, update, delete on public.irrigation_plans to authenticated;
grant select on public.weather_cache to authenticated;
grant select, insert, update, delete on public.mandi_prices to authenticated;
grant select, insert, update, delete on public.chat_sessions, public.chat_messages to authenticated;
grant select, update on public.notifications to authenticated;
grant select on public.rate_limits, public.audit_logs to authenticated;
grant select on public.diagnosis_progress to authenticated;
grant select on public.crops_with_current_stage to authenticated;

-- These helpers are called from authenticated RLS policies. Explicit execution
-- grants avoid policy failures when function defaults have been tightened.
revoke all on function public.current_app_role() from public, anon;
grant execute on function public.current_app_role() to authenticated, service_role;
revoke all on function public.can_access_diagnosis(uuid) from public, anon;
grant execute on function public.can_access_diagnosis(uuid) to authenticated, service_role;
revoke all on function public.can_access_profile(uuid) from public, anon;
grant execute on function public.can_access_profile(uuid) to authenticated, service_role;
