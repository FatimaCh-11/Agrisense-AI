alter table public.chat_messages
  add column source_used boolean not null default false;
