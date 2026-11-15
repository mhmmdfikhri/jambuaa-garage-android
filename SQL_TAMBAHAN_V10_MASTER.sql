-- JAMBUAA GARAGE V10 — MASTER PELANGGAN, KENDARAAN, DAN TRANSAKSI TERINTEGRASI
-- Jalankan satu kali setelah migrasi V6, V7_SINKRON, dan V9.
-- Data master baru memakai tabel khusus agar kompatibel dengan struktur tabel lama V7/V9.
-- SECURITY INVOKER: seluruh akses tetap mengikuti RLS.

create table if not exists public.garage_customers (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  name text not null check (length(trim(name)) > 0),
  phone text,
  normalized_phone text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint garage_customers_id_owner_key unique (id, owner_id)
);

create unique index if not exists garage_customers_owner_phone_uq
on public.garage_customers(owner_id, normalized_phone)
where normalized_phone is not null and normalized_phone <> '';

create index if not exists garage_customers_owner_name_idx
on public.garage_customers(owner_id, lower(name));

create table if not exists public.garage_vehicles (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  customer_id uuid not null references public.garage_customers(id) on delete cascade,
  vehicle_name text not null check (length(trim(vehicle_name)) > 0),
  plate_number text,
  normalized_plate text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint garage_vehicles_customer_owner_fk
    foreign key (customer_id, owner_id)
    references public.garage_customers(id, owner_id)
    on delete cascade
);

-- Unique composite key required by the composite FK above.
create unique index if not exists garage_customers_id_owner_uq
on public.garage_customers(id, owner_id);

create unique index if not exists garage_vehicles_owner_plate_uq
on public.garage_vehicles(owner_id, normalized_plate)
where normalized_plate is not null and normalized_plate <> '';

create index if not exists garage_vehicles_customer_idx
on public.garage_vehicles(customer_id);

alter table public.garage_customers enable row level security;
alter table public.garage_vehicles enable row level security;

drop policy if exists "garage customers owner access" on public.garage_customers;
create policy "garage customers owner access" on public.garage_customers
for all to authenticated using (owner_id = auth.uid()) with check (owner_id = auth.uid());

drop policy if exists "garage vehicles owner access" on public.garage_vehicles;
create policy "garage vehicles owner access" on public.garage_vehicles
for all to authenticated using (owner_id = auth.uid()) with check (owner_id = auth.uid());

alter table public.transactions
  add column if not exists master_customer_id uuid references public.garage_customers(id) on delete set null;
alter table public.transactions
  add column if not exists master_vehicle_id uuid references public.garage_vehicles(id) on delete set null;

create index if not exists transactions_master_customer_idx on public.transactions(master_customer_id);
create index if not exists transactions_master_vehicle_idx on public.transactions(master_vehicle_id);

create or replace function public.register_garage_customer_vehicle(
  p_customer_name text,
  p_phone text,
  p_vehicle_name text,
  p_plate_number text
)
returns jsonb
language plpgsql
security invoker
set search_path = public
as $$
declare
  v_customer_id uuid;
  v_vehicle_id uuid;
  v_phone text;
  v_plate text;
begin
  if auth.uid() is null then raise exception 'Sesi login tidak valid.'; end if;
  if nullif(trim(coalesce(p_customer_name,'')), '') is null
     or nullif(trim(coalesce(p_vehicle_name,'')), '') is null then
    raise exception 'Nama pelanggan dan motor wajib diisi.';
  end if;

  v_phone := regexp_replace(coalesce(p_phone,''), '[^0-9]', '', 'g');
  v_plate := upper(regexp_replace(coalesce(p_plate_number,''), '[^A-Z0-9]', '', 'gi'));

  if v_phone <> '' then
    select id into v_customer_id
    from public.garage_customers
    where owner_id=auth.uid() and normalized_phone=v_phone
    limit 1 for update;
  end if;

  if v_customer_id is null then
    insert into public.garage_customers(owner_id,name,phone,normalized_phone)
    values(auth.uid(),trim(p_customer_name),nullif(trim(coalesce(p_phone,'')),''),nullif(v_phone,''))
    returning id into v_customer_id;
  else
    update public.garage_customers
    set name=trim(p_customer_name),
        phone=nullif(trim(coalesce(p_phone,'')),''),
        updated_at=now()
    where id=v_customer_id and owner_id=auth.uid();
  end if;

  if v_plate <> '' then
    select id into v_vehicle_id
    from public.garage_vehicles
    where owner_id=auth.uid() and normalized_plate=v_plate
    limit 1 for update;
  end if;

  if v_vehicle_id is null then
    insert into public.garage_vehicles(owner_id,customer_id,vehicle_name,plate_number,normalized_plate)
    values(auth.uid(),v_customer_id,trim(p_vehicle_name),nullif(trim(coalesce(p_plate_number,'')),''),nullif(v_plate,''))
    returning id into v_vehicle_id;
  else
    update public.garage_vehicles
    set customer_id=v_customer_id, vehicle_name=trim(p_vehicle_name),
        plate_number=nullif(trim(coalesce(p_plate_number,'')),''),
        updated_at=now()
    where id=v_vehicle_id and owner_id=auth.uid();
  end if;

  return jsonb_build_object('customer_id',v_customer_id,'vehicle_id',v_vehicle_id);
end;
$$;

create or replace function public.create_service_transaction_v10(
  p_customer_name text,
  p_master_phone text,
  p_vehicle_name text,
  p_plate_number text,
  p_service_description text,
  p_labor_cost numeric,
  p_other_cost numeric,
  p_parts_cost numeric,
  p_total_bill numeric,
  p_paid numeric,
  p_service_date date,
  p_notes text,
  p_parts jsonb
)
returns jsonb
language plpgsql
security invoker
set search_path = public
as $$
declare
  v_master jsonb;
  v_master_customer_id uuid;
  v_master_vehicle_id uuid;
  v_customer_id uuid;
  v_vehicle_id uuid;
  v_transaction_id uuid;
  v_part record;
  v_sparepart_id uuid;
  v_stock integer;
  v_use integer;
  v_warnings jsonb := '[]'::jsonb;
  v_phone text;
  v_plate text;
begin
  if auth.uid() is null then raise exception 'Sesi login tidak valid.'; end if;
  if nullif(trim(coalesce(p_customer_name,'')), '') is null
     or nullif(trim(coalesce(p_vehicle_name,'')), '') is null then
    raise exception 'Nama pelanggan dan motor wajib diisi.';
  end if;
  if p_parts is null or jsonb_typeof(p_parts) <> 'array' or jsonb_array_length(p_parts)=0 then
    raise exception 'Minimal satu sparepart harus diisi.';
  end if;
  if coalesce(p_labor_cost,0)<0 or coalesce(p_other_cost,0)<0
     or coalesce(p_parts_cost,0)<0 or coalesce(p_total_bill,0)<0 or coalesce(p_paid,0)<0 then
    raise exception 'Nilai transaksi tidak boleh negatif.';
  end if;
  if coalesce(p_paid,0)>coalesce(p_total_bill,0) then raise exception 'DP tidak boleh melebihi total tagihan.'; end if;

  v_phone := regexp_replace(coalesce(p_master_phone,''), '[^0-9]', '', 'g');
  v_plate := upper(regexp_replace(coalesce(p_plate_number,''), '[^A-Z0-9]', '', 'gi'));

  if v_phone <> '' then
    select id into v_master_customer_id
    from public.garage_customers
    where owner_id=auth.uid() and normalized_phone=v_phone
    limit 1 for update;
  end if;
  if v_master_customer_id is null then
    insert into public.garage_customers(owner_id,name,phone,normalized_phone)
    values(auth.uid(),trim(p_customer_name),nullif(trim(coalesce(p_master_phone,'')),''),nullif(v_phone,''))
    returning id into v_master_customer_id;
  else
    update public.garage_customers
    set name=trim(p_customer_name), phone=nullif(trim(coalesce(p_master_phone,'')),''),
        updated_at=now()
    where id=v_master_customer_id and owner_id=auth.uid();
  end if;

  if v_plate <> '' then
    select id into v_master_vehicle_id
    from public.garage_vehicles
    where owner_id=auth.uid() and normalized_plate=v_plate
    limit 1 for update;
  end if;
  if v_master_vehicle_id is null then
    insert into public.garage_vehicles(owner_id,customer_id,vehicle_name,plate_number,normalized_plate)
    values(auth.uid(),v_master_customer_id,trim(p_vehicle_name),nullif(trim(coalesce(p_plate_number,'')),''),nullif(v_plate,''))
    returning id into v_master_vehicle_id;
  else
    update public.garage_vehicles
    set customer_id=v_master_customer_id,vehicle_name=trim(p_vehicle_name),
        plate_number=nullif(trim(coalesce(p_plate_number,'')),''),
        updated_at=now()
    where id=v_master_vehicle_id and owner_id=auth.uid();
  end if;

  -- Mirror into legacy tables to preserve compatibility with existing relations and screens.
  insert into public.customers(name,phone)
  values(trim(p_customer_name),nullif(trim(coalesce(p_master_phone,'')),'')) returning id into v_customer_id;

  insert into public.vehicles(customer_id,brand,model,plate_number)
  values(v_customer_id,trim(p_vehicle_name),trim(p_vehicle_name),nullif(trim(coalesce(p_plate_number,'')),'')) returning id into v_vehicle_id;

  insert into public.transactions(
    customer_id,vehicle_id,master_customer_id,master_vehicle_id,
    customer_name,vehicle_name,service_description,labor_cost,parts_cost,other_cost,
    total_bill,paid,service_date,notes
  ) values (
    v_customer_id,v_vehicle_id,v_master_customer_id,v_master_vehicle_id,
    trim(p_customer_name),trim(p_vehicle_name),
    coalesce(nullif(trim(p_service_description),''),'Servis motor'),
    coalesce(p_labor_cost,0),coalesce(p_parts_cost,0),coalesce(p_other_cost,0),
    coalesce(p_total_bill,0),coalesce(p_paid,0),coalesce(p_service_date,current_date),
    nullif(trim(coalesce(p_notes,'')),'')
  ) returning id into v_transaction_id;

  for v_part in
    select * from jsonb_to_recordset(p_parts) as x(name text,source text,qty integer,capital numeric,selling numeric)
  loop
    if nullif(trim(coalesce(v_part.name,'')),'') is null or coalesce(v_part.qty,0)<=0
       or coalesce(v_part.capital,0)<0 or coalesce(v_part.selling,0)<0
       or coalesce(v_part.source,'') not in ('job','stock') then
      raise exception 'Data salah satu item sparepart tidak valid.';
    end if;
    insert into public.transaction_items(transaction_id,item_name,quantity,capital_price,selling_price,source_type)
    values(v_transaction_id,trim(v_part.name),v_part.qty,coalesce(v_part.capital,0),coalesce(v_part.selling,0),v_part.source);

    if v_part.source='job' then
      insert into public.purchase_records(purchase_type,item_name,store_name,job_reference,quantity,unit_cost,unit_selling_price,purchase_date,transaction_id)
      values('job',trim(v_part.name),null,trim(p_customer_name)||' - '||trim(p_vehicle_name),v_part.qty,
             coalesce(v_part.capital,0),coalesce(v_part.selling,0),coalesce(p_service_date,current_date),v_transaction_id);
    else
      v_sparepart_id:=null; v_stock:=0;
      select s.id,coalesce(s.stock,0) into v_sparepart_id,v_stock
      from public.spareparts s where lower(trim(s.name))=lower(trim(v_part.name))
      order by s.id limit 1 for update;
      if v_sparepart_id is null then
        v_warnings:=v_warnings||jsonb_build_array('Ready stock tidak ditemukan: '||trim(v_part.name)||'.');
      else
        v_use:=least(greatest(v_stock,0),v_part.qty);
        if v_use>0 then update public.spareparts set stock=coalesce(stock,0)-v_use where id=v_sparepart_id; end if;
        if v_stock<v_part.qty then
          v_warnings:=v_warnings||jsonb_build_array('Stok '||trim(v_part.name)||' kurang; tersedia '||v_stock||', kebutuhan '||v_part.qty||'.');
        end if;
      end if;
    end if;
  end loop;

  return jsonb_build_object(
    'transaction_id',v_transaction_id,
    'master_customer_id',v_master_customer_id,
    'master_vehicle_id',v_master_vehicle_id,
    'warnings',v_warnings
  );
end;
$$;

grant execute on function public.register_garage_customer_vehicle(text,text,text,text) to authenticated;
grant execute on function public.create_service_transaction_v10(text,text,text,text,text,numeric,numeric,numeric,numeric,numeric,date,text,jsonb) to authenticated;
