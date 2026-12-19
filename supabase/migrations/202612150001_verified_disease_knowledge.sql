alter table public.diseases_kb
  add column is_verified boolean not null default false,
  add column verified_by uuid references public.profiles(id) on delete set null,
  add column verified_at timestamptz;

alter table public.diseases_kb
  add constraint diseases_kb_verification_consistency check (
    (is_verified and verified_by is not null and verified_at is not null and not is_sample_data)
    or (not is_verified and verified_by is null and verified_at is null)
  );

create index diseases_kb_verified_crop_idx
  on public.diseases_kb(crop_type, name_en)
  where is_verified and not is_sample_data;
