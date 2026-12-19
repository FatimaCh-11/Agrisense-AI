-- Additive metadata for future reviewed market imports. Apply only after review.
alter table public.mandi_prices
  add column if not exists source_url text,
  add column if not exists source_title text,
  add column if not exists source_institution text,
  add column if not exists collected_at timestamptz,
  add column if not exists original_unit text,
  add column if not exists original_min_price numeric,
  add column if not exists original_max_price numeric,
  add column if not exists original_point_price numeric,
  add column if not exists point_price_kind text,
  add column if not exists variety text,
  add column if not exists is_delayed boolean,
  add column if not exists verification_status text;
