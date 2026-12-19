create extension if not exists pgcrypto with schema extensions;
create type public.app_role as enum ('farmer','expert','admin');
create type public.app_language as enum ('en','ur');
create type public.soil_type as enum ('loam','clay','sandy','silt');
create type public.crop_type as enum ('wheat','cotton','maize','rice','potato','sugarcane');
create type public.diagnosis_severity as enum ('low','moderate','high');
create type public.diagnosis_status as enum ('ai_only','pending_review','expert_confirmed','expert_corrected');

create function public.set_updated_at() returns trigger language plpgsql set search_path=public as $$
begin new.updated_at=now(); return new; end $$;
create table public.profiles (
 id uuid primary key references auth.users(id) on delete cascade, full_name text not null default '', phone text,
 role public.app_role not null default 'farmer', preferred_language public.app_language not null default 'en',
 district text not null default 'Sahiwal', created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create trigger profiles_updated before update on public.profiles for each row execute function public.set_updated_at();
create table public.farms (
 id uuid primary key default gen_random_uuid(), owner_id uuid not null references public.profiles(id) on delete cascade,
 name text not null, district text not null, tehsil text not null default 'Sahiwal',
 latitude double precision not null check(latitude between -90 and 90), longitude double precision not null check(longitude between -180 and 180),
 area_acres numeric(10,2) not null check(area_acres>0), soil_type public.soil_type not null, is_sample_data boolean not null default false,
 created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create index farms_owner_idx on public.farms(owner_id);
create trigger farms_updated before update on public.farms for each row execute function public.set_updated_at();
create table public.crops (
 id uuid primary key default gen_random_uuid(), farm_id uuid not null references public.farms(id) on delete cascade,
 crop_type public.crop_type not null, variety text not null default '', sowing_date date not null,
 growth_stage text not null default 'seedling' check(growth_stage in ('seedling','vegetative','flowering','fruiting','maturity')),
 status text not null default 'active' check(status in ('active','harvested','removed')), is_sample_data boolean not null default false,
 created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create index crops_farm_idx on public.crops(farm_id);
create trigger crops_updated before update on public.crops for each row execute function public.set_updated_at();
create table public.diseases_kb (
 id uuid primary key default gen_random_uuid(), crop_type public.crop_type not null, name_en text not null, name_ur text not null,
 symptoms text not null, causes text not null, organic_treatment text not null, chemical_treatment text not null,
 prevention text not null, favorable_weather jsonb not null default '{}'::jsonb, severity_guide jsonb not null default '{}'::jsonb,
 source_reference text not null, is_sample_data boolean not null default false, created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(), unique(crop_type,name_en)
);
create index diseases_kb_crop_idx on public.diseases_kb(crop_type);
create trigger diseases_updated before update on public.diseases_kb for each row execute function public.set_updated_at();
create table public.diagnoses (
 id uuid primary key default gen_random_uuid(), farmer_id uuid not null references public.profiles(id) on delete cascade,
 crop_id uuid references public.crops(id) on delete set null, image_path text not null, ai_result jsonb not null,
 top_disease_id uuid references public.diseases_kb(id) on delete set null, confidence numeric(5,4) not null check(confidence between 0 and 1),
 severity public.diagnosis_severity not null, status public.diagnosis_status not null default 'ai_only',
 weather_snapshot jsonb not null default '{}'::jsonb, model_version text not null, prompt_version text not null,
 created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create index diagnoses_farmer_date_idx on public.diagnoses(farmer_id,created_at desc);
create index diagnoses_status_date_idx on public.diagnoses(status,created_at desc);
create index diagnoses_disease_idx on public.diagnoses(top_disease_id);
create trigger diagnoses_updated before update on public.diagnoses for each row execute function public.set_updated_at();
create table public.expert_assignments (
 diagnosis_id uuid primary key references public.diagnoses(id) on delete cascade, expert_id uuid not null references public.profiles(id) on delete cascade,
 assigned_at timestamptz not null default now(), assigned_by uuid references public.profiles(id)
);
create index expert_assignments_expert_idx on public.expert_assignments(expert_id);
create table public.expert_reviews (
 id uuid primary key default gen_random_uuid(), diagnosis_id uuid not null references public.diagnoses(id) on delete cascade,
 expert_id uuid not null references public.profiles(id), verdict text not null check(verdict in ('confirmed','corrected')),
 corrected_disease_id uuid references public.diseases_kb(id), notes text not null, created_at timestamptz not null default now(),
 unique(diagnosis_id,expert_id)
);
create index expert_reviews_expert_idx on public.expert_reviews(expert_id,created_at desc);
create table public.irrigation_plans (
 id uuid primary key default gen_random_uuid(), crop_id uuid not null references public.crops(id) on delete cascade,
 plan jsonb not null, generated_at timestamptz not null default now(), weather_basis jsonb not null default '{}'::jsonb
);
create index irrigation_plans_crop_idx on public.irrigation_plans(crop_id,generated_at desc);
create table public.weather_cache (
 id uuid primary key default gen_random_uuid(), lat_lng_key text not null unique, data jsonb not null, fetched_at timestamptz not null default now()
);
create table public.mandi_prices (
 id uuid primary key default gen_random_uuid(), crop_type public.crop_type not null, mandi_name text not null, district text not null,
 price_per_maund_pkr numeric(12,2) not null check(price_per_maund_pkr>0), date date not null, source text not null,
 is_sample_data boolean not null default false, created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
 unique(crop_type,mandi_name,date,source)
);
create index mandi_prices_lookup_idx on public.mandi_prices(crop_type,district,date desc);
create trigger mandi_prices_updated before update on public.mandi_prices for each row execute function public.set_updated_at();
create table public.chat_sessions (
 id uuid primary key default gen_random_uuid(), user_id uuid not null references public.profiles(id) on delete cascade,
 title text not null default 'New conversation', created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create index chat_sessions_user_idx on public.chat_sessions(user_id,updated_at desc);
create table public.chat_messages (
 id uuid primary key default gen_random_uuid(), session_id uuid not null references public.chat_sessions(id) on delete cascade,
 role text not null check(role in ('user','assistant','system')), content text not null,
 language public.app_language not null default 'en', flagged boolean not null default false, created_at timestamptz not null default now()
);
create index chat_messages_session_idx on public.chat_messages(session_id,created_at);
create table public.notifications (
 id uuid primary key default gen_random_uuid(), user_id uuid not null references public.profiles(id) on delete cascade,
 title text not null, body text not null, read boolean not null default false, created_at timestamptz not null default now()
);
create index notifications_user_idx on public.notifications(user_id,created_at desc);
create table public.rate_limits (
 user_id uuid not null references public.profiles(id) on delete cascade, endpoint text not null, window_start timestamptz not null,
 count integer not null default 0 check(count>=0), primary key(user_id,endpoint,window_start)
);
create table public.audit_logs (
 id uuid primary key default gen_random_uuid(), actor_id uuid references public.profiles(id) on delete set null,
 action text not null, entity text not null, entity_id uuid, metadata jsonb not null default '{}'::jsonb, created_at timestamptz not null default now()
);
create index audit_logs_date_idx on public.audit_logs(created_at desc);
create index audit_logs_actor_idx on public.audit_logs(actor_id,created_at desc);

create function public.current_app_role() returns public.app_role language sql stable security definer set search_path=public as $$
 select role from public.profiles where id=(select auth.uid())
$$;
create function public.can_access_diagnosis(target_id uuid) returns boolean language sql stable security definer set search_path=public as $$
 select exists(select 1 from public.diagnoses d where d.id=target_id and (
  d.farmer_id=(select auth.uid()) or
  (public.current_app_role()='expert' and (d.status='pending_review' or exists(select 1 from public.expert_assignments a where a.diagnosis_id=d.id and a.expert_id=(select auth.uid())))) or
  public.current_app_role()='admin'))
$$;
create function public.create_profile_for_auth_user() returns trigger language plpgsql security definer set search_path=public as $$
begin
 insert into public.profiles(id,full_name,role,preferred_language,district)
 values(new.id,coalesce(new.raw_user_meta_data->>'full_name',''),
 'farmer',
 coalesce((new.raw_user_meta_data->>'preferred_language')::public.app_language,'en'),
 coalesce(new.raw_user_meta_data->>'district','Sahiwal'));
 return new;
end $$;
create trigger on_auth_user_created after insert on auth.users for each row execute function public.create_profile_for_auth_user();
create function public.log_audit_event() returns trigger language plpgsql security definer set search_path=public as $$
declare row_id uuid; actor uuid; action_name text;
begin
 row_id:=coalesce((to_jsonb(new)->>'id')::uuid,(to_jsonb(old)->>'id')::uuid);
 actor:=coalesce((to_jsonb(new)->>'actor_id')::uuid,(to_jsonb(new)->>'expert_id')::uuid,auth.uid());
 action_name:=case when tg_op='INSERT' then lower(tg_table_name)||'.created' when tg_op='UPDATE' then lower(tg_table_name)||'.updated' else lower(tg_table_name)||'.deleted' end;
 insert into public.audit_logs(actor_id,action,entity,entity_id,metadata)
 values(actor,action_name,tg_table_name,row_id,jsonb_build_object('operation',tg_op));
 return coalesce(new,old);
end $$;
create trigger audit_diagnoses after insert or update or delete on public.diagnoses for each row execute function public.log_audit_event();
create trigger audit_reviews after insert or update or delete on public.expert_reviews for each row execute function public.log_audit_event();
create trigger audit_kb after insert or update or delete on public.diseases_kb for each row execute function public.log_audit_event();
create trigger audit_mandi after insert or update or delete on public.mandi_prices for each row execute function public.log_audit_event();
create trigger audit_profile_roles after update on public.profiles for each row when(old.role is distinct from new.role) execute function public.log_audit_event();

alter table public.profiles enable row level security;
alter table public.farms enable row level security;
alter table public.crops enable row level security;
alter table public.diseases_kb enable row level security;
alter table public.diagnoses enable row level security;
alter table public.expert_assignments enable row level security;
alter table public.expert_reviews enable row level security;
alter table public.irrigation_plans enable row level security;
alter table public.weather_cache enable row level security;
alter table public.mandi_prices enable row level security;
alter table public.chat_sessions enable row level security;
alter table public.chat_messages enable row level security;
alter table public.notifications enable row level security;
alter table public.rate_limits enable row level security;
alter table public.audit_logs enable row level security;

create policy profiles_read on public.profiles for select to authenticated using(id=(select auth.uid()) or public.current_app_role() in ('expert','admin'));
create policy profiles_self_update on public.profiles for update to authenticated using(id=(select auth.uid())) with check(id=(select auth.uid()));
create policy profiles_admin on public.profiles for all to authenticated using(public.current_app_role()='admin') with check(public.current_app_role()='admin');
create policy farms_owner on public.farms for all to authenticated using(owner_id=(select auth.uid()) or public.current_app_role()='admin') with check(owner_id=(select auth.uid()) or public.current_app_role()='admin');
create policy farms_expert_read on public.farms for select to authenticated using(public.current_app_role()='expert' and exists(
 select 1 from public.diagnoses d where d.farmer_id=farms.owner_id and (d.status='pending_review' or exists(
  select 1 from public.expert_assignments a where a.diagnosis_id=d.id and a.expert_id=(select auth.uid())
 ))));
create policy crops_owner on public.crops for all to authenticated using(exists(select 1 from public.farms f where f.id=farm_id and (f.owner_id=(select auth.uid()) or public.current_app_role()='admin'))) with check(exists(select 1 from public.farms f where f.id=farm_id and (f.owner_id=(select auth.uid()) or public.current_app_role()='admin')));
create policy crops_expert_read on public.crops for select to authenticated using(public.current_app_role()='expert' and exists(
 select 1 from public.diagnoses d where d.crop_id=crops.id and public.can_access_diagnosis(d.id)
));
create policy diagnoses_read on public.diagnoses for select to authenticated using(public.can_access_diagnosis(id));
-- Diagnosis results are written by server-side Edge Functions using the service role.
create policy assignments_read on public.expert_assignments for select to authenticated using(expert_id=(select auth.uid()) or public.current_app_role()='admin');
create policy assignments_admin on public.expert_assignments for all to authenticated using(public.current_app_role()='admin') with check(public.current_app_role()='admin');
create policy reviews_read on public.expert_reviews for select to authenticated using(public.can_access_diagnosis(diagnosis_id));
create policy reviews_create on public.expert_reviews for insert to authenticated with check(expert_id=(select auth.uid()) and public.current_app_role()='expert' and public.can_access_diagnosis(diagnosis_id));
create policy reviews_update on public.expert_reviews for update to authenticated using(expert_id=(select auth.uid()) or public.current_app_role()='admin') with check(expert_id=(select auth.uid()) or public.current_app_role()='admin');
create policy kb_read on public.diseases_kb for select to authenticated using(true);
create policy kb_admin_write on public.diseases_kb for all to authenticated using(public.current_app_role()='admin') with check(public.current_app_role()='admin');
create policy irrigation_owner on public.irrigation_plans for all to authenticated using(exists(select 1 from public.crops c join public.farms f on f.id=c.farm_id where c.id=crop_id and (f.owner_id=(select auth.uid()) or public.current_app_role()='admin'))) with check(exists(select 1 from public.crops c join public.farms f on f.id=c.farm_id where c.id=crop_id and (f.owner_id=(select auth.uid()) or public.current_app_role()='admin')));
create policy weather_read on public.weather_cache for select to authenticated using(true);
create policy prices_read on public.mandi_prices for select to authenticated using(true);
create policy prices_admin_write on public.mandi_prices for all to authenticated using(public.current_app_role()='admin') with check(public.current_app_role()='admin');
create policy chats_owner on public.chat_sessions for all to authenticated using(user_id=(select auth.uid()) or public.current_app_role()='admin') with check(user_id=(select auth.uid()) or public.current_app_role()='admin');
create policy messages_owner on public.chat_messages for all to authenticated using(exists(select 1 from public.chat_sessions s where s.id=session_id and (s.user_id=(select auth.uid()) or public.current_app_role()='admin'))) with check(exists(select 1 from public.chat_sessions s where s.id=session_id and (s.user_id=(select auth.uid()) or public.current_app_role()='admin')));
create policy notifications_owner on public.notifications for all to authenticated using(user_id=(select auth.uid()) or public.current_app_role()='admin') with check(user_id=(select auth.uid()) or public.current_app_role()='admin');
create policy rate_limits_read on public.rate_limits for select to authenticated using(user_id=(select auth.uid()) or public.current_app_role()='admin');
create policy audit_admin_read on public.audit_logs for select to authenticated using(public.current_app_role()='admin');

insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('leaf-images','leaf-images',false,5242880,array['image/jpeg','image/png','image/webp'])
on conflict(id) do update set public=false,file_size_limit=5242880,allowed_mime_types=array['image/jpeg','image/png','image/webp'];
-- Reads are served through short-lived signed URLs issued by trusted server-side functions.
create policy leaf_images_owner_insert on storage.objects for insert to authenticated with check(bucket_id='leaf-images' and (storage.foldername(name))[1]=(select auth.uid())::text);
create policy leaf_images_owner_delete on storage.objects for delete to authenticated using(bucket_id='leaf-images' and (storage.foldername(name))[1]=(select auth.uid())::text);
alter publication supabase_realtime add table public.notifications;

-- Keep modification timestamps on mutable operational and user-facing records.
alter table public.expert_reviews add column updated_at timestamptz not null default now();
alter table public.irrigation_plans add column created_at timestamptz not null default now(), add column updated_at timestamptz not null default now();
alter table public.notifications add column updated_at timestamptz not null default now();
alter table public.rate_limits add column created_at timestamptz not null default now(), add column updated_at timestamptz not null default now();
alter table public.audit_logs add column updated_at timestamptz not null default now();
alter table public.chat_messages add column updated_at timestamptz not null default now();
alter table public.weather_cache add column created_at timestamptz not null default now(), add column updated_at timestamptz not null default now();
create trigger reviews_updated before update on public.expert_reviews for each row execute function public.set_updated_at();
create trigger irrigation_updated before update on public.irrigation_plans for each row execute function public.set_updated_at();
create trigger notifications_updated before update on public.notifications for each row execute function public.set_updated_at();
create trigger rate_limits_updated before update on public.rate_limits for each row execute function public.set_updated_at();
create trigger messages_updated before update on public.chat_messages for each row execute function public.set_updated_at();
create trigger weather_updated before update on public.weather_cache for each row execute function public.set_updated_at();

-- The live stage is derived from the sowing date at query time, so it advances without a daily write job.
create view public.crops_with_current_stage with (security_invoker=true) as
select c.id,c.farm_id,c.crop_type,c.variety,c.sowing_date,c.status,c.is_sample_data,c.created_at,c.updated_at,
 case c.crop_type
  when 'wheat' then case when current_date-c.sowing_date<=20 then 'seedling' when current_date-c.sowing_date<=55 then 'vegetative' when current_date-c.sowing_date<=100 then 'flowering' else 'maturity' end
  when 'cotton' then case when current_date-c.sowing_date<=30 then 'seedling' when current_date-c.sowing_date<=60 then 'vegetative' when current_date-c.sowing_date<=110 then 'flowering' when current_date-c.sowing_date<=160 then 'fruiting' else 'maturity' end
  when 'maize' then case when current_date-c.sowing_date<=15 then 'seedling' when current_date-c.sowing_date<=45 then 'vegetative' when current_date-c.sowing_date<=75 then 'flowering' else 'maturity' end
  when 'rice' then case when current_date-c.sowing_date<=25 then 'seedling' when current_date-c.sowing_date<=60 then 'vegetative' when current_date-c.sowing_date<=95 then 'flowering' else 'maturity' end
  when 'potato' then case when current_date-c.sowing_date<=25 then 'seedling' when current_date-c.sowing_date<=55 then 'vegetative' when current_date-c.sowing_date<=85 then 'flowering' else 'maturity' end
  when 'sugarcane' then case when current_date-c.sowing_date<=45 then 'seedling' when current_date-c.sowing_date<=180 then 'vegetative' when current_date-c.sowing_date<=300 then 'flowering' else 'maturity' end
 end as growth_stage
from public.crops c;
create function public.can_access_profile(target_id uuid) returns boolean
language sql stable security definer set search_path=public as $$
 select target_id=(select auth.uid()) or public.current_app_role()='admin' or (
  public.current_app_role()='expert' and exists(select 1 from public.diagnoses d where d.farmer_id=target_id and
   (d.status='pending_review' or exists(select 1 from public.expert_assignments a where a.diagnosis_id=d.id and a.expert_id=(select auth.uid()))))
 )
$$;
drop policy profiles_read on public.profiles;
create policy profiles_read on public.profiles for select to authenticated using(public.can_access_profile(id));

create function public.prevent_self_role_change() returns trigger language plpgsql set search_path=public as $$
begin
 if old.role is distinct from new.role and current_user not in ('postgres','service_role','supabase_admin')
   and public.current_app_role() is distinct from 'admin' then
  raise exception 'Only an administrator can change account roles';
 end if;
 return new;
end $$;
create trigger protect_profile_role before update of role on public.profiles for each row execute function public.prevent_self_role_change();

create or replace function public.log_audit_event() returns trigger language plpgsql security definer set search_path=public as $$
declare row_id uuid; actor uuid; action_name text; payload jsonb;
begin
 payload:=case when tg_op='DELETE' then to_jsonb(old) else to_jsonb(new) end;
 row_id:=nullif(payload->>'id','')::uuid;
 actor:=coalesce(nullif(payload->>'actor_id','')::uuid,nullif(payload->>'expert_id','')::uuid,auth.uid());
 action_name:=case when tg_op='INSERT' then lower(tg_table_name)||'.created' when tg_op='UPDATE' then lower(tg_table_name)||'.updated' else lower(tg_table_name)||'.deleted' end;
 insert into public.audit_logs(actor_id,action,entity,entity_id,metadata)
 values(actor,action_name,tg_table_name,row_id,jsonb_build_object('operation',tg_op));
 if tg_op='DELETE' then return old; else return new; end if;
end $$;

create function public.record_login() returns void language plpgsql security definer set search_path=public as $$
begin
 insert into public.audit_logs(actor_id,action,entity,metadata)
 values(auth.uid(),'auth.login','auth',jsonb_build_object('channel','email_password'));
end $$;
revoke all on function public.record_login() from public;
grant execute on function public.record_login() to authenticated;
