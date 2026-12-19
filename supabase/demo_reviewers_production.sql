-- Safe reviewer setup for the linked production project.
-- Creates only farmer/expert demo identities; never creates a public admin.
-- Shared credentials are intentionally public in the reviewer app.
-- All farm/crop records created here are marked as sample data.

begin;

insert into auth.users(
  id, instance_id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at
)
values
  (
    '10000000-0000-4000-8000-000000000001',
    '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
    'farmer@agrisense.demo', extensions.crypt('AgriDemo2026!', extensions.gen_salt('bf')),
    now(), '{"provider":"email","providers":["email"]}',
    '{"full_name":"Ayesha Malik","role":"farmer","district":"Sahiwal"}', now(), now()
  ),
  (
    '10000000-0000-4000-8000-000000000002',
    '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated',
    'expert@agrisense.demo', extensions.crypt('AgriDemo2026!', extensions.gen_salt('bf')),
    now(), '{"provider":"email","providers":["email"]}',
    '{"full_name":"Dr. Hamza Rafiq","role":"expert","district":"Sahiwal"}', now(), now()
  )
on conflict (id) do nothing;

-- Supabase Auth expects token columns to contain empty strings rather than NULL.
-- This also repairs these fields if the provisioning script is re-run.
update auth.users
set confirmation_token = '',
    recovery_token = '',
    email_change_token_new = '',
    email_change = '',
    phone_change = '',
    phone_change_token = '',
    email_change_token_current = '',
    reauthentication_token = ''
where id in (
  '10000000-0000-4000-8000-000000000001',
  '10000000-0000-4000-8000-000000000002'
);

insert into auth.identities(id, user_id, identity_data, provider, provider_id, created_at, updated_at)
values
  (
    '30000000-0000-4000-8000-000000000001',
    '10000000-0000-4000-8000-000000000001',
    '{"sub":"10000000-0000-4000-8000-000000000001","email":"farmer@agrisense.demo"}',
    'email', 'farmer@agrisense.demo', now(), now()
  ),
  (
    '30000000-0000-4000-8000-000000000002',
    '10000000-0000-4000-8000-000000000002',
    '{"sub":"10000000-0000-4000-8000-000000000002","email":"expert@agrisense.demo"}',
    'email', 'expert@agrisense.demo', now(), now()
  )
on conflict (provider_id, provider) do nothing;

-- Ignore untrusted signup metadata when assigning the database role.
update public.profiles
set full_name = 'Ayesha Malik', role = 'farmer', district = 'Sahiwal'
where id = '10000000-0000-4000-8000-000000000001';
update public.profiles
set full_name = 'Dr. Hamza Rafiq', role = 'expert', district = 'Sahiwal'
where id = '10000000-0000-4000-8000-000000000002';

insert into public.farms(
  id, owner_id, name, district, tehsil, latitude, longitude,
  area_acres, soil_type, is_sample_data
)
values
  (
    '20000000-0000-4000-8000-000000000001',
    '10000000-0000-4000-8000-000000000001',
    'Chak 88/6-R Demo Farm', 'Sahiwal', 'Sahiwal',
    30.6612, 73.1085, 8.00, 'loam', true
  )
on conflict (id) do nothing;

insert into public.crops(farm_id, crop_type, variety, sowing_date, growth_stage, status, is_sample_data)
select sample.farm_id, sample.crop_type, sample.variety, current_date - sample.days_old,
       sample.growth_stage, 'active', true
from (values
  ('20000000-0000-4000-8000-000000000001'::uuid, 'wheat'::public.crop_type, 'Faisalabad-2008', 100, 'flowering'),
  ('20000000-0000-4000-8000-000000000001'::uuid, 'cotton'::public.crop_type, 'CIM-602', 70, 'vegetative'),
  ('20000000-0000-4000-8000-000000000001'::uuid, 'maize'::public.crop_type, 'YH-1898', 45, 'vegetative')
) as sample(farm_id, crop_type, variety, days_old, growth_stage)
where not exists (
  select 1 from public.crops existing
  where existing.farm_id = sample.farm_id
    and existing.crop_type = sample.crop_type
    and existing.variety = sample.variety
    and existing.is_sample_data
);

commit;
