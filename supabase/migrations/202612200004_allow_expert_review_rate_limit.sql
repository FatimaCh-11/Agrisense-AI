-- submit-expert-review uses this server-side bucket. It was missing from the
-- production endpoint allowlist, so every expert submission failed before
-- reaching the review transaction.
create or replace function public.consume_rate_limit(
  p_user_id uuid,
  p_endpoint text,
  p_limit integer,
  p_window_seconds integer
) returns boolean
language plpgsql
security definer
set search_path = public
as $$
declare
  v_window timestamptz;
  v_count integer;
begin
  if p_user_id is null
    or p_endpoint not in (
      'diagnose-crop', 'weather-forecast', 'irrigation-plan',
      'kisan-chat', 'request-expert-review', 'expert-review'
    )
    or p_limit < 1 or p_window_seconds < 1 then
    raise exception 'Invalid rate limit request';
  end if;
  v_window := to_timestamp(floor(extract(epoch from now()) / p_window_seconds) * p_window_seconds);
  insert into public.rate_limits(user_id, endpoint, window_start, count)
  values (p_user_id, p_endpoint, v_window, 1)
  on conflict (user_id, endpoint, window_start)
  do update set count = public.rate_limits.count + 1, updated_at = now()
  returning count into v_count;
  return v_count <= p_limit;
end;
$$;

revoke all on function public.consume_rate_limit(uuid, text, integer, integer) from public, anon, authenticated;
grant execute on function public.consume_rate_limit(uuid, text, integer, integer) to service_role;
