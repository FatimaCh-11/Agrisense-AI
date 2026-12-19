-- Sample farms/crops stay visible to their owner, but farmer accounts cannot
-- mutate the shared seeded examples. Administrators retain support access.
drop policy if exists farms_owner on public.farms;
create policy farms_read_owner on public.farms for select to authenticated
  using (owner_id = (select auth.uid()) or public.current_app_role() = 'admin');
create policy farms_insert_owner on public.farms for insert to authenticated
  with check ((owner_id = (select auth.uid()) and not is_sample_data)
    or public.current_app_role() = 'admin');
create policy farms_update_owner on public.farms for update to authenticated
  using ((owner_id = (select auth.uid()) and not is_sample_data)
    or public.current_app_role() = 'admin')
  with check ((owner_id = (select auth.uid()) and not is_sample_data)
    or public.current_app_role() = 'admin');
create policy farms_delete_owner on public.farms for delete to authenticated
  using ((owner_id = (select auth.uid()) and not is_sample_data)
    or public.current_app_role() = 'admin');

drop policy if exists crops_owner on public.crops;
create policy crops_read_owner on public.crops for select to authenticated
  using (exists (
    select 1 from public.farms f where f.id = farm_id
      and (f.owner_id = (select auth.uid()) or public.current_app_role() = 'admin')
  ));
create policy crops_insert_owner on public.crops for insert to authenticated
  with check (
    (not is_sample_data and exists (
      select 1 from public.farms f where f.id = farm_id
        and f.owner_id = (select auth.uid()) and not f.is_sample_data
    )) or public.current_app_role() = 'admin'
  );
create policy crops_update_owner on public.crops for update to authenticated
  using (
    (not is_sample_data and exists (
      select 1 from public.farms f where f.id = farm_id
        and f.owner_id = (select auth.uid()) and not f.is_sample_data
    )) or public.current_app_role() = 'admin'
  )
  with check (
    (not is_sample_data and exists (
      select 1 from public.farms f where f.id = farm_id
        and f.owner_id = (select auth.uid()) and not f.is_sample_data
    )) or public.current_app_role() = 'admin'
  );
create policy crops_delete_owner on public.crops for delete to authenticated
  using (
    (not is_sample_data and exists (
      select 1 from public.farms f where f.id = farm_id
        and f.owner_id = (select auth.uid()) and not f.is_sample_data
    )) or public.current_app_role() = 'admin'
  );
