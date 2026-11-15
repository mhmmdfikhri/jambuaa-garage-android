-- JAMBUAA GARAGE V7: pengurangan stok aman per ID sparepart.
-- Jalankan sekali di Supabase > SQL Editor > New query.
create or replace function public.decrease_sparepart_stock(p_id uuid, p_qty integer)
returns boolean
language plpgsql
security invoker
set search_path = public
as $$
declare
  affected integer;
begin
  if p_qty is null or p_qty <= 0 then
    raise exception 'Jumlah pengurangan stok harus lebih dari 0';
  end if;
  update public.spareparts
     set stock = stock - p_qty
   where id = p_id
     and coalesce(stock, 0) >= p_qty;
  get diagnostics affected = row_count;
  return affected = 1;
end;
$$;

grant execute on function public.decrease_sparepart_stock(uuid, integer) to authenticated;
