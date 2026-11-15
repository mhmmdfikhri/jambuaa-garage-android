-- JAMBUAA GARAGE V9 — OPERASI DATABASE ATOMIK
-- Jalankan SATU KALI di Supabase > SQL Editor setelah migrasi V6, V7, dan V7_SINKRON.
-- Fungsi menggunakan SECURITY INVOKER agar tetap tunduk pada RLS dan auth.uid() pengguna login.
-- Jika satu langkah gagal, seluruh perubahan dalam fungsi otomatis di-ROLLBACK.

create or replace function public.create_service_transaction(
  p_customer_name text,
  p_phone text,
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
  v_customer_id uuid;
  v_vehicle_id uuid;
  v_transaction_id uuid;
  v_part record;
  v_sparepart_id uuid;
  v_stock integer;
  v_use integer;
  v_warnings jsonb := '[]'::jsonb;
begin
  if auth.uid() is null then
    raise exception 'Sesi login tidak valid.';
  end if;
  if nullif(trim(p_customer_name), '') is null
     or nullif(trim(p_vehicle_name), '') is null then
    raise exception 'Nama pelanggan dan motor wajib diisi.';
  end if;
  if p_parts is null or jsonb_typeof(p_parts) <> 'array'
     or jsonb_array_length(p_parts) = 0 then
    raise exception 'Minimal satu sparepart harus diisi.';
  end if;
  if coalesce(p_labor_cost,0) < 0 or coalesce(p_other_cost,0) < 0
     or coalesce(p_parts_cost,0) < 0 or coalesce(p_total_bill,0) < 0
     or coalesce(p_paid,0) < 0 then
    raise exception 'Nilai transaksi tidak boleh negatif.';
  end if;
  if coalesce(p_paid,0) > coalesce(p_total_bill,0) then
    raise exception 'DP tidak boleh melebihi total tagihan.';
  end if;

  insert into public.customers(name, phone)
  values (trim(p_customer_name), nullif(trim(coalesce(p_phone,'')), ''))
  returning id into v_customer_id;

  insert into public.vehicles(customer_id, brand, model, plate_number)
  values (v_customer_id, trim(p_vehicle_name), trim(p_vehicle_name),
          nullif(trim(coalesce(p_plate_number,'')), ''))
  returning id into v_vehicle_id;

  insert into public.transactions(
    customer_id, vehicle_id, customer_name, vehicle_name,
    service_description, labor_cost, parts_cost, other_cost,
    total_bill, paid, service_date, notes
  ) values (
    v_customer_id, v_vehicle_id, trim(p_customer_name), trim(p_vehicle_name),
    coalesce(nullif(trim(p_service_description),''),'Servis motor'),
    coalesce(p_labor_cost,0), coalesce(p_parts_cost,0), coalesce(p_other_cost,0),
    coalesce(p_total_bill,0), coalesce(p_paid,0), coalesce(p_service_date,current_date),
    nullif(trim(coalesce(p_notes,'')), '')
  ) returning id into v_transaction_id;

  for v_part in
    select *
    from jsonb_to_recordset(p_parts) as x(
      name text, source text, qty integer, capital numeric, selling numeric
    )
  loop
    if nullif(trim(coalesce(v_part.name,'')), '') is null
       or coalesce(v_part.qty,0) <= 0
       or coalesce(v_part.capital,0) < 0
       or coalesce(v_part.selling,0) < 0
       or coalesce(v_part.source,'') not in ('job','stock') then
      raise exception 'Data salah satu item sparepart tidak valid.';
    end if;

    insert into public.transaction_items(
      transaction_id, item_name, quantity, capital_price, selling_price, source_type
    ) values (
      v_transaction_id, trim(v_part.name), v_part.qty,
      coalesce(v_part.capital,0), coalesce(v_part.selling,0), v_part.source
    );

    if v_part.source = 'job' then
      insert into public.purchase_records(
        purchase_type, item_name, store_name, job_reference, quantity,
        unit_cost, unit_selling_price, purchase_date, transaction_id
      ) values (
        'job', trim(v_part.name), null,
        trim(p_customer_name)||' - '||trim(p_vehicle_name),
        v_part.qty, coalesce(v_part.capital,0), coalesce(v_part.selling,0),
        coalesce(p_service_date,current_date), v_transaction_id
      );
    else
      v_sparepart_id := null;
      v_stock := 0;
      select s.id, coalesce(s.stock,0)
        into v_sparepart_id, v_stock
      from public.spareparts s
      where lower(trim(s.name)) = lower(trim(v_part.name))
      order by s.id
      limit 1
      for update;

      if v_sparepart_id is null then
        v_warnings := v_warnings || jsonb_build_array(
          'Ready stock tidak ditemukan untuk: '||trim(v_part.name)||'. Stok tidak dikurangi.'
        );
      else
        v_use := least(greatest(v_stock,0), v_part.qty);
        if v_use > 0 then
          update public.spareparts
             set stock = coalesce(stock,0) - v_use
           where id = v_sparepart_id;
        end if;
        if v_stock < v_part.qty then
          v_warnings := v_warnings || jsonb_build_array(
            'Stok '||trim(v_part.name)||' kurang: tersedia '||v_stock||
            ', dibutuhkan '||v_part.qty||'. Stok dikurangi sebanyak yang tersedia.'
          );
        end if;
      end if;
    end if;
  end loop;

  return jsonb_build_object(
    'transaction_id', v_transaction_id,
    'warnings', v_warnings
  );
end;
$$;

create or replace function public.record_sparepart_purchase(
  p_purchase_type text,
  p_item_name text,
  p_store_name text,
  p_job_reference text,
  p_quantity integer,
  p_unit_cost numeric,
  p_unit_selling_price numeric,
  p_purchase_date date
)
returns jsonb
language plpgsql
security invoker
set search_path = public
as $$
declare
  v_sparepart_id uuid;
  v_stock integer;
  v_purchase_id uuid;
begin
  if auth.uid() is null then
    raise exception 'Sesi login tidak valid.';
  end if;
  if p_purchase_type not in ('job','stock') then
    raise exception 'Jenis pembelian tidak valid.';
  end if;
  if nullif(trim(coalesce(p_item_name,'')), '') is null
     or coalesce(p_quantity,0) <= 0
     or coalesce(p_unit_cost,0) < 0
     or coalesce(p_unit_selling_price,0) < 0 then
    raise exception 'Data pembelian tidak valid.';
  end if;

  insert into public.purchase_records(
    purchase_type, item_name, store_name, job_reference, quantity,
    unit_cost, unit_selling_price, purchase_date
  ) values (
    p_purchase_type, trim(p_item_name),
    nullif(trim(coalesce(p_store_name,'')), ''),
    nullif(trim(coalesce(p_job_reference,'')), ''),
    p_quantity, coalesce(p_unit_cost,0), coalesce(p_unit_selling_price,0),
    coalesce(p_purchase_date,current_date)
  ) returning id into v_purchase_id;

  if p_purchase_type = 'stock' then
    v_sparepart_id := null;
    select s.id, coalesce(s.stock,0)
      into v_sparepart_id, v_stock
    from public.spareparts s
    where lower(trim(s.name)) = lower(trim(p_item_name))
    order by s.id
    limit 1
    for update;

    if v_sparepart_id is null then
      insert into public.spareparts(name, stock, capital_price, selling_price)
      values (trim(p_item_name), p_quantity, coalesce(p_unit_cost,0),
              coalesce(p_unit_selling_price,0));
    else
      update public.spareparts
         set stock = coalesce(stock,0) + p_quantity,
             capital_price = case when coalesce(p_unit_cost,0) > 0 then p_unit_cost else capital_price end,
             selling_price = case when coalesce(p_unit_selling_price,0) > 0 then p_unit_selling_price else selling_price end
       where id = v_sparepart_id;
    end if;
  end if;

  return jsonb_build_object('purchase_id', v_purchase_id);
end;
$$;

grant execute on function public.create_service_transaction(
  text,text,text,text,text,numeric,numeric,numeric,numeric,numeric,date,text,jsonb
) to authenticated;

grant execute on function public.record_sparepart_purchase(
  text,text,text,text,integer,numeric,numeric,date
) to authenticated;
