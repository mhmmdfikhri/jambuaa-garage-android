-- Jalankan sekali di Supabase > SQL Editor > New query
create table if not exists public.purchase_records (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  purchase_type text not null check (purchase_type in ('job','stock')),
  item_name text not null,
  store_name text not null,
  job_reference text,
  quantity integer not null default 1 check (quantity > 0),
  unit_cost numeric(14,2) not null default 0 check (unit_cost >= 0),
  unit_selling_price numeric(14,2) not null default 0 check (unit_selling_price >= 0),
  purchase_date date not null default current_date,
  created_at timestamptz not null default now()
);

alter table public.purchase_records enable row level security;
drop policy if exists "owner manages own purchase records" on public.purchase_records;
create policy "owner manages own purchase records"
on public.purchase_records
for all
using (owner_id = auth.uid())
with check (owner_id = auth.uid());
