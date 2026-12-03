# Phase 4: free affiliate dashboard and protected store ownership

This phase adds two static front ends backed by a Supabase migration:

- `affiliate.html`: free email/password registration, personal referral links, verified-signup attribution, eligible sales and commission totals, and payout request/status views.
- `store-owner.html`: owner sign-in and a one-time ownership claim guarded by verified account email and a server-managed authorization allowlist.
- `supabase/migrations/202612030001_phase4_owner_affiliate.sql`: RLS-protected tables, verified-signup attribution trigger, atomic one-owner claim RPC, and payout request RPC.

## Free setup

1. Create a free Supabase project and enable email/password auth with email confirmation. The UI, database migration, and basic Auth usage are free within the provider's current free-tier limits; limits and provider terms can change.
2. In the Supabase SQL editor, run `supabase/migrations/202612030001_phase4_owner_affiliate.sql` once.
3. Add `supabase-config.js` beside `affiliate.html` and `store-owner.html`, copying `supabase-config.example.js` and replacing its values with the project's URL and **public anon/publishable key**. This key is intended for browser use and is protected by RLS. Never place the service-role key in any static page, repository, or client bundle.
4. Configure the Auth site's URL and allowed redirect URLs for your local preview and eventual deployed domain.
5. Authorize the store owner from the SQL editor using the exact verified account email, in lowercase: `insert into public.store_owner_authorizations(email) values ('owner@example.com');`. Only a trusted project administrator should run this statement. Do not expose authorization management to public users. The first authorized, verified user to claim wins; later claims are rejected permanently by the singleton row.
6. Publish the static files using your free static hosting option and link to `affiliate.html` and `store-owner.html` from the navigation when ready.

## Sales and payouts: important boundary

The browser cannot create sales, alter commission values, mark payouts paid, or claim an owner slot by editing local storage. Sale rows must be inserted by a trusted server/Edge Function only after validating a payment provider's signed webhook. Do not accept client-supplied `gross_amount`, `commission_amount`, or `status`. A trusted administrator/payment process updates sale and payout statuses. The static dashboard is usable for registration/referrals and displays real records once that integration exists; without a payment backend there will be no genuine eligible sales and no actual payout processing. No upgrade or paid provider is required for the code or local demo, but real payment processing may have provider fees.

## Validation notes

The referral trigger attributes a signup only once the Auth user is email-verified, and prevents self-referrals. Tables are private under RLS. Owner authorization is maintained outside the public UI; the owner claim uses an atomic unique singleton insert to prevent race-condition double claims. Test using two separate verified accounts and a development Supabase project before launch.
