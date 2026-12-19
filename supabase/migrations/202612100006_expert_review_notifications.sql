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
    or p_endpoint not in ('diagnose-crop','weather-forecast','irrigation-plan','kisan-chat','expert-review')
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

-- Review submission and farmer notification are committed together.
create or replace function public.submit_expert_review(
  p_expert_id uuid,
  p_diagnosis_id uuid,
  p_verdict text,
  p_corrected_disease_id uuid,
  p_notes text
) returns public.diagnosis_status
language plpgsql
security definer
set search_path = public
as $$
declare
  v_diagnosis public.diagnoses%rowtype;
  v_role public.app_role;
  v_crop_type public.crop_type;
  v_disease_crop public.crop_type;
  v_language public.app_language;
  v_new_status public.diagnosis_status;
begin
  if p_expert_id is null or p_diagnosis_id is null or p_verdict is null
    or p_verdict not in ('confirmed','corrected')
    or length(btrim(coalesce(p_notes,''))) not between 1 and 2000 then
    raise exception 'Invalid review details';
  end if;
  if (p_verdict = 'corrected' and p_corrected_disease_id is null)
    or (p_verdict = 'confirmed' and p_corrected_disease_id is not null) then
    raise exception 'Correction details do not match the selected verdict';
  end if;

  select role into v_role from public.profiles where id = p_expert_id;
  if v_role is distinct from 'expert'::public.app_role then
    raise exception 'Only an expert can submit a review';
  end if;
  select * into v_diagnosis from public.diagnoses where id = p_diagnosis_id for update;
  if not found then raise exception 'Diagnosis not found'; end if;
  if v_diagnosis.status <> 'pending_review' then
    raise exception 'This diagnosis is no longer awaiting review';
  end if;
  if exists (select 1 from public.expert_reviews r where r.diagnosis_id = p_diagnosis_id) then
    raise exception 'This diagnosis has already been reviewed';
  end if;

  select c.crop_type into v_crop_type from public.crops c where c.id = v_diagnosis.crop_id;
  if v_crop_type is null and v_diagnosis.top_disease_id is not null then
    select crop_type into v_crop_type from public.diseases_kb where id = v_diagnosis.top_disease_id;
  end if;
  if p_verdict = 'corrected' then
    select crop_type into v_disease_crop from public.diseases_kb where id = p_corrected_disease_id;
    if v_disease_crop is null or (v_crop_type is not null and v_disease_crop <> v_crop_type) then
      raise exception 'Choose a knowledge-base disease for this crop';
    end if;
    v_new_status := 'expert_corrected';
  else
    v_new_status := 'expert_confirmed';
  end if;

  insert into public.expert_reviews(diagnosis_id,expert_id,verdict,corrected_disease_id,notes)
  values (p_diagnosis_id,p_expert_id,p_verdict,p_corrected_disease_id,btrim(p_notes));
  update public.diagnoses set
    status = v_new_status,
    top_disease_id = case when p_verdict = 'corrected' then p_corrected_disease_id else top_disease_id end
  where id = p_diagnosis_id;

  select preferred_language into v_language from public.profiles where id = v_diagnosis.farmer_id;
  if v_language = 'ur' then
    insert into public.notifications(user_id,title,body)
    values(v_diagnosis.farmer_id,'ماہر نے فصل کی تشخیص کا جائزہ لیا','آپ کی تشخیص کا ماہر نے جائزہ لیا ہے۔ نتیجہ دیکھنے کے لیے فصل ڈاکٹر کی تاریخ کھولیں۔');
  else
    insert into public.notifications(user_id,title,body)
    values(v_diagnosis.farmer_id,'An expert reviewed your crop diagnosis','Your diagnosis has been reviewed. Open Crop Doctor history to see the result.');
  end if;
  return v_new_status;
end;
$$;

revoke all on function public.submit_expert_review(uuid,uuid,text,uuid,text) from public, anon, authenticated;
grant execute on function public.submit_expert_review(uuid,uuid,text,uuid,text) to service_role;
