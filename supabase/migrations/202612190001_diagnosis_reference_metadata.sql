-- Optional metadata is populated only after source and agronomist review.
alter table public.diseases_kb
  add column pathogen_scientific_name text,
  add column treatment_approved_by uuid references public.profiles(id),
  add column treatment_approved_at timestamptz,
  add constraint diseases_kb_treatment_approval_pair check (
    (treatment_approved_by is null and treatment_approved_at is null)
    or (treatment_approved_by is not null and treatment_approved_at is not null)
  );

-- A review applies to the exact guidance and reference that was reviewed.
create function public.clear_disease_treatment_approval() returns trigger
language plpgsql set search_path = public as $$
begin
  if row(new.crop_type, new.name_en, new.pathogen_scientific_name,
         new.organic_treatment, new.chemical_treatment, new.prevention, new.source_reference)
     is distinct from
     row(old.crop_type, old.name_en, old.pathogen_scientific_name,
         old.organic_treatment, old.chemical_treatment, old.prevention, old.source_reference) then
    new.treatment_approved_by := null;
    new.treatment_approved_at := null;
  end if;
  return new;
end;
$$;

create trigger diseases_kb_clear_treatment_approval
  before update on public.diseases_kb
  for each row execute function public.clear_disease_treatment_approval();
