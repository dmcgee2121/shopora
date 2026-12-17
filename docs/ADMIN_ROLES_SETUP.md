# Real admin accounts (replaces the demo admin)

1. Open Supabase, SQL editor, paste `supabase/migrations/2026-12-17_admin_roles_and_product_security.sql`, run it.
   This locks the `products` and `product_images` tables so only admins can change them (before this, they had no row-level security), and lets admins read all orders and customers.
2. Sign up on the site with your real email, then run the one-line `update public.profiles ... role = 'admin'` at the bottom of that file with your email.
3. Sign in at `/login` and open `/admin`. Your account now has admin access.
4. On any live site, set `VITE_SHOPORA_RUNTIME_MODE=production` in Netlify. This switches off the built-in demo admin login (`admin@shopora.demo`).
5. Test: a normal customer account must get "admin access required" at `/admin` and must not be able to edit products.

Note: admin pages for orders and customers still read mostly browser-local demo data; wiring them to Supabase is a later step.
