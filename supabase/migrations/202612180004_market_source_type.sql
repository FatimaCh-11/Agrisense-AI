-- Optional provenance classification for newly reviewed observations.
alter table public.mandi_prices
  add column if not exists source_type text;
