-- Jalankan sekali di Supabase > SQL Editor > New query.
-- Mendukung pilihan sumber barang per baris transaksi dan sinkronisasi pembelian khusus pelanggan.
alter table public.transaction_items
  add column if not exists source_type text not null default 'job';

alter table public.transaction_items
  drop constraint if exists transaction_items_source_type_check;
alter table public.transaction_items
  add constraint transaction_items_source_type_check
  check (source_type in ('job','stock'));

alter table public.purchase_records
  alter column store_name drop not null;

alter table public.purchase_records
  add column if not exists transaction_id uuid null references public.transactions(id) on delete set null;

create index if not exists purchase_records_transaction_id_idx
  on public.purchase_records(transaction_id);
