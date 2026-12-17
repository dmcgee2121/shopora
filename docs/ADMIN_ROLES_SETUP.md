# Real admin accounts (replaces the demo admin)

**What this does, in plain words:** right now the Supabase `products` table has no lock on it, so in theory anyone with the site's public key could change or delete your products. After these steps, everyone can still *see* products, but only accounts marked as **admin** can add, edit or delete them. You become the first admin.

You only do this once. It takes about 10 minutes.

## Step 1. Back up first (1 minute)

In Supabase, open your project, go to **Database → Backups**. If you are on the free plan, instead open **Table Editor → products**, and use **Export → CSV** so you have a copy of your products.

## Step 2. Run the security SQL (2 minutes)

1. In Supabase, click **SQL Editor** in the left menu, then **New query**.
2. Open `supabase/migrations/2026-12-17_admin_roles_and_product_security.sql` from this repo, copy all of it, and paste it in.
3. Click **Run**. You should see "Success. No rows returned".

It is safe to run again if you are unsure whether it worked.

## Step 3. Make yourself an admin (3 minutes)

1. On your Shopora site, go to `/register` and sign up with your real email (skip this if you already have an account). Confirm the email if Supabase asks you to.
2. Back in the Supabase **SQL Editor**, run this one line, with your own email in place of the example:

   ```sql
   update public.profiles set role = 'admin' where email = 'you@example.com';
   ```

   It should say "1 row affected". If it says 0, the email doesn't match: check spelling, or look in **Table Editor → profiles**.
3. On the site, sign out, sign back in at `/login`, and open `/admin`. You are now a real admin.

Customers can never make themselves admin: the site is not allowed to change the `role` column.

## Step 4. Turn off the demo admin on the live site (2 minutes)

In Netlify: **Site configuration → Environment variables → Add a variable**.

- Key: `VITE_SHOPORA_RUNTIME_MODE`
- Value: `production`

Then **Deploys → Trigger deploy → Deploy site**. This switches off the built-in `admin@shopora.demo` login on the live site.

Heads up: the demo admin is not a Supabase account, so once Step 2 is done it can no longer save product changes to Supabase. It will show "Only admin accounts can change products". Use your real admin account instead.

## Step 5. Check it worked (2 minutes)

1. Sign up a second, test customer account (any email you own) and sign in with it.
2. Open `/admin`. You should see "admin access required".
3. Sign back in with your admin account, edit a product's price, save, and refresh the page. The new price should stay.

## If something goes wrong

To undo the product lock only, run this in the SQL Editor:

```sql
alter table public.products disable row level security;
alter table public.product_images disable row level security;
```

## Still to do later

The admin Orders and Customers pages still show mostly browser-local demo data. Wiring them to Supabase is a later step.
