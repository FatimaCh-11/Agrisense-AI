-- Notify the shared expert queue when a diagnosis enters review.
create function public.notify_experts_of_review_request() returns trigger
language plpgsql set search_path = public as $$
begin
  if new.status = 'pending_review' then
    if tg_op = 'INSERT' then
      null;
    elsif old.status = 'pending_review' then
      return new;
    end if;

    insert into public.notifications(user_id, title, body)
    select id,
      case when preferred_language = 'ur' then 'فصل کے جائزے کی نئی درخواست'
           else 'New crop review request' end,
      case when preferred_language = 'ur' then 'نئی درخواست دیکھنے کے لیے ماہر کی فہرست کھولیں۔'
           else 'Open the expert review queue to inspect the new request.' end
    from public.profiles where role = 'expert';
  end if;
  return new;
end;
$$;

create trigger diagnoses_notify_experts
  after insert or update of status on public.diagnoses
  for each row execute function public.notify_experts_of_review_request();
