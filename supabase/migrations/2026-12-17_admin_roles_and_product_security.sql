-- ShopOra: real admin roles and locked-down product tables.
-- NOT applied automatically. Review it, then run it once in the Supabase SQL editor.
-- Safe to run more than once.

-- 1) Helper that answers "is the signed-in user an admin?" using profiles.role.
--    SECURITY DEFINER lets it read profiles without exposing other people's rows.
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

-- 2) Products and product images: anyone can read, only admins can change.
alter table public.products enable row level security;
alter table public.product_images enable row level security;

drop policy if exists "Anyone can read products" on public.products;
create policy "Anyone can read products"
on public.products for select to anon, authenticated using (true);

drop policy if exists "Admins can insert products" on public.products;
create policy "Admins can insert products"
on public.products for insert to authenticated with check (public.is_admin());

drop policy if exists "Admins can update products" on public.products;
create policy "Admins can update products"
on public.products for update to authenticated
using (public.is_admin()) with check (public.is_admin());

drop policy if exists "Admins can delete products" on public.products;
create policy "Admins can delete products"
on public.products for delete to authenticated using (public.is_admin());

drop policy if exists "Anyone can read product images" on public.product_images;
create policy "Anyone can read product images"
on public.product_images for select to anon, authenticated using (true);

drop policy if exists "Admins can insert product images" on public.product_images;
create policy "Admins can insert product images"
on public.product_images for insert to authenticated with check (public.is_admin());

drop policy if exists "Admins can update product images" on public.product_images;
create policy "Admins can update product images"
on public.product_images for update to authenticated
using (public.is_admin()) with check (public.is_admin());

drop policy if exists "Admins can delete product images" on public.product_images;
create policy "Admins can delete product images"
on public.product_images for delete to authenticated using (public.is_admin());

revoke all on public.products from anon, authenticated;
revoke all on public.product_images from anon, authenticated;
grant select on public.products, public.product_images to anon, authenticated;
grant insert, update, delete on public.products, public.product_images to authenticated;

-- 3) Admins can read all orders, order items and profiles (for the admin pages).
drop policy if exists "Admins can read all orders" on public.orders;
create policy "Admins can read all orders"
on public.orders for select to authenticated using (public.is_admin());

drop policy if exists "Admins can read all order items" on public.order_items;
create policy "Admins can read all order items"
on public.order_items for select to authenticated using (public.is_admin());

drop policy if exists "Admins can read all profiles" on public.profiles;
create policy "Admins can read all profiles"
on public.profiles for select to authenticated using (public.is_admin());

-- 4) Let admins edit their own name, phone and address too.
--    The old rule only allowed saving a profile whose role is 'customer', so an admin's
--    own profile edits were refused. Nobody can change the role column from the site
--    anyway (only name, email, phone and address columns are granted for updates).
drop policy if exists "Profiles can update own profile" on public.profiles;
create policy "Profiles can update own profile"
on public.profiles for update to authenticated
using ((select auth.uid()) = id)
with check ((select auth.uid()) = id);

-- Re-state the column rule so this stays true even if schema.sql was only partly run.
revoke update on public.profiles from authenticated;
grant update (first_name, last_name, email, phone, default_shipping_address) on public.profiles to authenticated;

-- 5) To make YOURSELF the first admin, sign up on the site, then run this once
--    (replace the email). Customers can never do this themselves.
-- update public.profiles set role = 'admin' where email = 'you@example.com';
