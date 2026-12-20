-- Keep publication verification distinct from agronomist review.
alter table public.diseases_kb
  add column source_name text,
  add column source_verified boolean not null default false,
  add column source_verified_at timestamptz,
  add column spreading_nature text,
  add column source_notes text,
  add column publication_date date,
  add column agronomist_review_status text not null default 'pending'
    check (agronomist_review_status in ('pending', 'approved', 'rejected')),
  add column agronomist_reviewed_by uuid references public.profiles(id),
  add column agronomist_reviewed_at timestamptz,
  add column agronomist_review_notes text,
  add column agronomist_review_checklist jsonb not null default '{}'::jsonb,
  add constraint diseases_kb_source_verification_pair check (
    (source_verified and source_verified_at is not null and source_name is not null and btrim(source_name) <> '' and btrim(source_reference) <> '')
    or (not source_verified and source_verified_at is null)
  ),
  add constraint diseases_kb_agronomist_review_pair check (
    (agronomist_review_status = 'pending' and agronomist_reviewed_by is null and agronomist_reviewed_at is null)
    or (agronomist_review_status in ('approved', 'rejected') and agronomist_reviewed_by is not null and agronomist_reviewed_at is not null)
  ),
  add constraint diseases_kb_review_approval_consistency check (
    (agronomist_review_status <> 'approved' or is_verified)
    and (agronomist_review_status <> 'rejected' or not is_verified)
  );

create index diseases_kb_source_candidates_idx
  on public.diseases_kb(crop_type, name_en)
  where source_verified and not is_sample_data;

-- Any edit to disease facts invalidates an earlier agronomist decision. Edits to
-- citation metadata also invalidate source verification and require re-checking.
create function public.reset_disease_review_on_edit() returns trigger
language plpgsql set search_path = public as $$
begin
  if row(new.crop_type, new.name_en, new.name_ur, new.pathogen_scientific_name,
         new.symptoms, new.causes, new.organic_treatment, new.chemical_treatment,
         new.prevention, new.favorable_weather, new.severity_guide)
     is distinct from
     row(old.crop_type, old.name_en, old.name_ur, old.pathogen_scientific_name,
         old.symptoms, old.causes, old.organic_treatment, old.chemical_treatment,
         old.prevention, old.favorable_weather, old.severity_guide) then
    new.is_verified := false;
    new.verified_by := null;
    new.verified_at := null;
    new.agronomist_review_status := 'pending';
    new.agronomist_reviewed_by := null;
    new.agronomist_reviewed_at := null;
    new.agronomist_review_notes := null;
    new.agronomist_review_checklist := '{}'::jsonb;
    new.treatment_approved_by := null;
    new.treatment_approved_at := null;
  end if;
  if row(new.source_name, new.source_reference, new.spreading_nature,
         new.source_notes, new.publication_date)
     is distinct from
     row(old.source_name, old.source_reference, old.spreading_nature,
         old.source_notes, old.publication_date) then
    new.source_verified := false;
    new.source_verified_at := null;
  end if;
  return new;
end;
$$;

create trigger diseases_kb_reset_review_on_edit
  before update on public.diseases_kb
  for each row execute function public.reset_disease_review_on_edit();

-- Qualified agronomists are provisioned by an administrator as the `expert` role.
-- The application must not treat source verification as agronomist approval.
create or replace function public.review_disease_kb(
  p_disease_id uuid,
  p_decision text,
  p_notes text,
  p_checklist jsonb
) returns public.diseases_kb
language plpgsql security definer set search_path = public as $$
declare
  v_row public.diseases_kb;
  v_checklist jsonb := coalesce(p_checklist, '{}'::jsonb);
begin
  if (select public.current_app_role()) <> 'expert' then
    raise exception using errcode = '42501', message = 'expert_role_required';
  end if;
  if p_decision not in ('approved', 'rejected') then
    raise exception using errcode = '22023', message = 'invalid_disease_review_decision';
  end if;
  if p_notes is null or length(btrim(p_notes)) < 3 or length(p_notes) > 2000 then
    raise exception using errcode = '22023', message = 'review_notes_required';
  end if;
  if p_decision = 'approved' and not (
    coalesce((v_checklist->>'symptoms_verified')::boolean, false)
    and coalesce((v_checklist->>'conditions_verified')::boolean, false)
    and coalesce((v_checklist->>'prevention_verified')::boolean, false)
    and coalesce((v_checklist->>'management_verified')::boolean, false)
  ) then
    raise exception using errcode = '22023', message = 'all_review_checks_required';
  end if;

  update public.diseases_kb
     set agronomist_review_status = p_decision,
         agronomist_reviewed_by = (select auth.uid()),
         agronomist_reviewed_at = now(),
         agronomist_review_notes = btrim(p_notes),
         agronomist_review_checklist = v_checklist,
         is_verified = (p_decision = 'approved'),
         verified_by = case when p_decision = 'approved' then (select auth.uid()) else null end,
         verified_at = case when p_decision = 'approved' then now() else null end,
         treatment_approved_by = case
           when p_decision = 'approved'
            and coalesce((v_checklist->>'management_verified')::boolean, false)
            and (length(btrim(organic_treatment)) > 0 or length(btrim(chemical_treatment)) > 0 or length(btrim(prevention)) > 0)
           then (select auth.uid()) else null end,
         treatment_approved_at = case
           when p_decision = 'approved'
            and coalesce((v_checklist->>'management_verified')::boolean, false)
            and (length(btrim(organic_treatment)) > 0 or length(btrim(chemical_treatment)) > 0 or length(btrim(prevention)) > 0)
           then now() else null end
   where id = p_disease_id and not is_sample_data
   returning * into v_row;
  if not found then
    raise exception using errcode = 'P0002', message = 'disease_record_not_found';
  end if;
  return v_row;
end;
$$;

revoke all on function public.review_disease_kb(uuid, text, text, jsonb) from public, anon;
grant execute on function public.review_disease_kb(uuid, text, text, jsonb) to authenticated;

-- Prevent administrators using the table API from self-asserting expert review
-- or source verification. Ordinary knowledge editing remains available.
revoke insert, update on public.diseases_kb from authenticated;
grant insert (
  crop_type, name_en, name_ur, symptoms, causes, organic_treatment,
  chemical_treatment, prevention, favorable_weather, severity_guide,
  source_reference, is_sample_data, pathogen_scientific_name, source_name,
  spreading_nature, source_notes, publication_date
) on public.diseases_kb to authenticated;
grant update (
  crop_type, name_en, name_ur, symptoms, causes, organic_treatment,
  chemical_treatment, prevention, favorable_weather, severity_guide,
  source_reference, is_sample_data, pathogen_scientific_name, source_name,
  spreading_nature, source_notes, publication_date
) on public.diseases_kb to authenticated;
