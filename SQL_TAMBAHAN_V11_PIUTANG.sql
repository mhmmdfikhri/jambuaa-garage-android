-- JAMBUAA GARAGE V11 — PIUTANG, PEMBAYARAN LANJUTAN, DAN AUDIT PEMBAYARAN
-- Jalankan SATU KALI setelah SQL V10 berhasil diterapkan.
-- Tidak mengubah nominal transaksi historis; payment_records hanya mencatat pembayaran
-- lanjutan yang dimasukkan setelah V11 aktif.

create table if not exists public.payment_records (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  transaction_id uuid not null references public.transactions(id) on delete restrict,
  customer_name text not null,
  vehicle_name text not null,
  amount numeric(14,2) not null check (amount > 0),
  payment_date date not null default current_date,
  method text,
  created_at timestamptz not null default now()
);

create index if not exists payment_records_owner_date_idx
  on public.payment_records(owner_id, payment_date desc);
create index if not exists payment_records_transaction_idx
  on public.payment_records(transaction_id);

alter table public.payment_records enable row level security;
drop policy if exists "payment records owner access" on public.payment_records;
create policy "payment records owner access"
on public.payment_records
for all to authenticated
using (owner_id = auth.uid())
with check (owner_id = auth.uid());

create or replace function public.record_transaction_payment_v11(
  p_transaction_id uuid,
  p_amount numeric,
  p_payment_date date,
  p_method text
)
returns jsonb
language plpgsql
security invoker
set search_path = public
as $$
declare
  v_tx record;
  v_new_paid numeric(14,2);
  v_due numeric(14,2);
  v_payment_id uuid;
begin
  if auth.uid() is null then
    raise exception 'Sesi login tidak valid.';
  end if;
  if p_transaction_id is null or coalesce(p_amount,0) <= 0 then
    raise exception 'Transaksi dan nominal pembayaran wajib valid.';
  end if;

  -- Lock baris transaksi supaya dua pembayaran bersamaan tidak melewati total tagihan.
  select id, customer_name, vehicle_name, total_bill, paid
    into v_tx
  from public.transactions
  where id = p_transaction_id
  for update;

  if not found then
    raise exception 'Transaksi tidak ditemukan atau tidak dapat diakses.';
  end if;

  v_due := greatest(0, coalesce(v_tx.total_bill,0) - coalesce(v_tx.paid,0));
  if p_amount > v_due then
    raise exception 'Pembayaran melebihi sisa tagihan sebesar %.', v_due;
  end if;

  v_new_paid := coalesce(v_tx.paid,0) + p_amount;

  insert into public.payment_records(
    owner_id, transaction_id, customer_name, vehicle_name,
    amount, payment_date, method
  ) values (
    auth.uid(), p_transaction_id, v_tx.customer_name, v_tx.vehicle_name,
    p_amount, coalesce(p_payment_date,current_date),
    nullif(trim(coalesce(p_method,'')),'')
  ) returning id into v_payment_id;

  update public.transactions
     set paid = v_new_paid
   where id = p_transaction_id;

  return jsonb_build_object(
    'payment_id', v_payment_id,
    'transaction_id', p_transaction_id,
    'paid_total', v_new_paid,
    'remaining_due', greatest(0, coalesce(v_tx.total_bill,0) - v_new_paid)
  );
end;
$$;

grant execute on function public.record_transaction_payment_v11(uuid,numeric,date,text)
to authenticated;
