-- Atomic per-user request budget for server-side AI endpoints.
create function public.consume_rate_limit(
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
  if p_user_id is null or p_endpoint <> 'diagnose-crop' or p_limit < 1 or p_window_seconds < 1 then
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

create table public.diagnosis_progress (
  id uuid primary key,
  user_id uuid not null references public.profiles(id) on delete cascade,
  stage text not null check (stage in ('checking_image','analysing_leaf','checking_weather','preparing_advice')),
  updated_at timestamptz not null default now()
);
create index diagnosis_progress_user_idx on public.diagnosis_progress(user_id);
alter table public.diagnosis_progress enable row level security;
create policy diagnosis_progress_owner_read on public.diagnosis_progress for select to authenticated using (user_id = (select auth.uid()));
create trigger diagnosis_progress_updated before update on public.diagnosis_progress for each row execute function public.set_updated_at();
alter publication supabase_realtime add table public.diagnosis_progress;
