-- ShopOra: live admin data (customers + order status) and stock that goes down when an order is paid.
-- NOT applied automatically. Review it, then run it once in the Supabase SQL editor.
-- Safe to run more than once. Works with or without the admin-roles migration.

-- 0) "Is the signed-in user an admin?" (same helper as the admin-roles migration).
create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.profiles
    where id = (select auth.uid()) and role = 'admin'
  );
$$;

revoke all on function public.is_admin() from public, anon;
grant execute on function public.is_admin() to authenticated;

-- 1) Admin customers list: every profile plus the products they saved.
create or replace function public.get_admin_customers()
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
begin
  if auth.uid() is null then
    raise exception 'Not authenticated.';
  end if;

  if not public.is_admin() then
    raise exception 'Admin access required.';
  end if;

  return coalesce(
    (
      select jsonb_agg(
        jsonb_build_object(
          'id', p.id,
          'first_name', p.first_name,
          'last_name', p.last_name,
          'email', p.email,
          'phone', p.phone,
          'role', p.role,
          'created_at', p.created_at,
          'saved_product_ids', coalesce(
            (select jsonb_agg(s.product_id order by s.created_at) from public.saved_items s where s.user_id = p.id),
            '[]'::jsonb
          )
        )
        order by p.created_at desc
      )
      from public.profiles p
    ),
    '[]'::jsonb
  );
end;
$$;

revoke all on function public.get_admin_customers() from public, anon;
grant execute on function public.get_admin_customers() to authenticated;

-- 2) Admins can change an order's fulfilment status (pending -> shipped, etc.).
create or replace function public.admin_update_order_status(target_order_id uuid, new_status text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  clean_status text := lower(trim(coalesce(new_status, '')));
  updated_order public.orders%rowtype;
begin
  if auth.uid() is null then
    raise exception 'Not authenticated.';
  end if;

  if not public.is_admin() then
    raise exception 'Admin access required.';
  end if;

  if clean_status not in ('pending', 'processing', 'shipped', 'delivered', 'cancelled') then
    raise exception 'Unknown order status: %', new_status;
  end if;

  update public.orders
  set status = clean_status
  where id = target_order_id
  returning * into updated_order;

  if not found then
    raise exception 'Order not found.';
  end if;

  return to_jsonb(updated_order)
    || jsonb_build_object(
      'items',
      coalesce(
        (select jsonb_agg(to_jsonb(oi) order by oi.created_at asc) from public.order_items oi where oi.order_id = updated_order.id),
        '[]'::jsonb
      )
    );
end;
$$;

revoke all on function public.admin_update_order_status(uuid, text) from public, anon;
grant execute on function public.admin_update_order_status(uuid, text) to authenticated;

-- 3) Lower stock when an order is paid. Only the Stripe webhook (service role) can call this.
--    inventory_deducted_at makes it run once per order, even when Stripe sends the
--    "paid" event more than once. Stock never goes below 0.
alter table public.orders
  add column if not exists inventory_deducted_at timestamptz;

create or replace function public.deduct_inventory_for_paid_order(target_order_id uuid)
returns boolean
language plpgsql
security definer
set search_path = public
as $$
declare
  claimed_order_id uuid;
begin
  update public.orders
  set inventory_deducted_at = now()
  where id = target_order_id
    and inventory_deducted_at is null
    and lower(coalesce(payment_status, '')) = 'paid'
  returning id into claimed_order_id;

  if claimed_order_id is null then
    return false;
  end if;

  update public.products p
  set stock_count = greatest(0, coalesce(p.stock_count, 0) - sold.quantity)
  from (
    select resolved.product_id, sum(resolved.quantity) as quantity
    from (
      select
        coalesce(
          oi.product_id,
          (select pr.id from public.products pr where oi.sku is not null and pr.sku = oi.sku limit 1)
        ) as product_id,
        greatest(coalesce(oi.quantity, 0), 0) as quantity
      from public.order_items oi
      where oi.order_id = claimed_order_id
    ) resolved
    where resolved.product_id is not null
    group by resolved.product_id
  ) sold
  where p.id = sold.product_id;

  return true;
end;
$$;

revoke all on function public.deduct_inventory_for_paid_order(uuid) from public, anon, authenticated;
grant execute on function public.deduct_inventory_for_paid_order(uuid) to service_role;
