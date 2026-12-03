/* This Source Code Form is subject to the terms of the Mozilla Public
 * License, v. 2.0. If a copy of the MPL was not distributed with this
 * file, You can obtain one at https://mozilla.org/MPL/2.0/. */
-- Phase 4: server-enforced single-owner claim and affiliate ledger.
-- Apply once to a Supabase project. Never expose the service-role key in the browser.

create table if not exists public.store_owner_authorizations (
  email text primary key check (email = lower(email)),
  added_at timestamptz not null default now()
);

create table if not exists public.store_owner_claim (
  singleton boolean primary key default true check (singleton),
  user_id uuid not null unique references auth.users(id) on delete restrict,
  claimed_at timestamptz not null default now()
);

create table if not exists public.affiliate_profiles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  referral_code text not null unique check (referral_code ~ '^[A-Za-z0-9_-]{3,32}$'),
  created_at timestamptz not null default now()
);

create table if not exists public.affiliate_referrals (
  id bigint generated always as identity primary key,
  affiliate_user_id uuid not null references public.affiliate_profiles(user_id) on delete restrict,
  referred_user_id uuid not null unique references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  check (affiliate_user_id <> referred_user_id)
);

create table if not exists public.affiliate_sales (
  id bigint generated always as identity primary key,
  affiliate_user_id uuid not null references public.affiliate_profiles(user_id) on delete restrict,
  order_reference text not null unique,
  gross_amount numeric(12,2) not null check (gross_amount > 0),
  commission_amount numeric(12,2) not null check (commission_amount >= 0),
  status text not null default 'eligible' check (status in ('eligible', 'paid', 'void')),
  created_at timestamptz not null default now()
);

create table if not exists public.affiliate_payout_requests (
  id bigint generated always as identity primary key,
  affiliate_user_id uuid not null references public.affiliate_profiles(user_id) on delete restrict,
  amount numeric(12,2) not null check (amount > 0),
  status text not null default 'requested' check (status in ('requested', 'processing', 'paid', 'rejected')),
  requested_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists affiliate_referrals_owner_idx on public.affiliate_referrals(affiliate_user_id);
create index if not exists affiliate_sales_owner_status_idx on public.affiliate_sales(affiliate_user_id, status);
create index if not exists affiliate_payout_owner_idx on public.affiliate_payout_requests(affiliate_user_id, requested_at desc);

alter table public.store_owner_authorizations enable row level security;
alter table public.store_owner_claim enable row level security;
alter table public.affiliate_profiles enable row level security;
alter table public.affiliate_referrals enable row level security;
alter table public.affiliate_sales enable row level security;
alter table public.affiliate_payout_requests enable row level security;

-- Clients can read only their own affiliate records. Writes go through trusted RPCs.
create policy affiliate_profile_read_self on public.affiliate_profiles for select to authenticated using (user_id = auth.uid());
create policy affiliate_referral_read_owner on public.affiliate_referrals for select to authenticated using (affiliate_user_id = auth.uid());
create policy affiliate_sales_read_owner on public.affiliate_sales for select to authenticated using (affiliate_user_id = auth.uid());
create policy affiliate_payout_read_owner on public.affiliate_payout_requests for select to authenticated using (affiliate_user_id = auth.uid());

revoke all on public.store_owner_authorizations, public.store_owner_claim from anon, authenticated;
revoke all on public.affiliate_profiles, public.affiliate_referrals, public.affiliate_sales, public.affiliate_payout_requests from anon, authenticated;
grant select on public.affiliate_profiles, public.affiliate_referrals, public.affiliate_sales, public.affiliate_payout_requests to authenticated;

create or replace function public.attribute_verified_referral()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_code text;
  v_affiliate uuid;
begin
  if new.email_confirmed_at is null then
    return new;
  end if;
  if tg_op = 'UPDATE' and old.email_confirmed_at is not null then
    return new;
  end if;

  v_code := nullif(trim(new.raw_user_meta_data ->> 'referral_code'), '');
  if v_code is null then
    return new;
  end if;

  select p.user_id into v_affiliate
  from public.affiliate_profiles p
  where lower(p.referral_code) = lower(v_code);

  if v_affiliate is not null and v_affiliate <> new.id then
    insert into public.affiliate_referrals(affiliate_user_id, referred_user_id)
    values (v_affiliate, new.id)
    on conflict (referred_user_id) do nothing;
  end if;
  return new;
end;
$$;

 drop trigger if exists auth_user_verified_referral on auth.users;
create trigger auth_user_verified_referral
after insert or update on auth.users
for each row execute function public.attribute_verified_referral();

create or replace function public.register_affiliate(p_referral_code text)
returns public.affiliate_profiles
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_profile public.affiliate_profiles;
  v_code text := trim(p_referral_code);
begin
  if auth.uid() is null then
    raise exception 'Sign in to register for the free affiliate program';
  end if;
  if v_code is null or v_code !~ '^[A-Za-z0-9_-]{3,32}$' then
    raise exception 'Referral code must be 3–32 letters, numbers, underscores, or hyphens';
  end if;
  insert into public.affiliate_profiles(user_id, referral_code)
  values (auth.uid(), v_code)
  returning * into v_profile;
  return v_profile;
exception when unique_violation then
  raise exception 'This referral code is already in use, or you already have an affiliate account';
end;
$$;

create or replace function public.request_affiliate_payout()
returns public.affiliate_payout_requests
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user uuid := auth.uid();
  v_available numeric(12,2);
  v_payout public.affiliate_payout_requests;
begin
  if v_user is null then
    raise exception 'Sign in to request a payout';
  end if;
  perform 1 from public.affiliate_profiles where user_id = v_user for update;
  if not found then
    raise exception 'Register for the affiliate program first';
  end if;

  select coalesce((select sum(s.commission_amount) from public.affiliate_sales s
    where s.affiliate_user_id = v_user and s.status = 'eligible'), 0)
    - coalesce((select sum(p.amount) from public.affiliate_payout_requests p
    where p.affiliate_user_id = v_user and p.status in ('requested', 'processing')), 0)
    into v_available;

  if v_available <= 0 then
    raise exception 'There is no eligible commission balance to request';
  end if;
  insert into public.affiliate_payout_requests(affiliate_user_id, amount)
  values (v_user, v_available)
  returning * into v_payout;
  return v_payout;
end;
$$;

create or replace function public.get_store_owner_claim_status()
returns table(is_claimed boolean, is_current_user_owner boolean)
language sql
stable
security definer
set search_path = ''
as $$
  select exists(select 1 from public.store_owner_claim),
         exists(select 1 from public.store_owner_claim where user_id = auth.uid());
$$;

create or replace function public.claim_store_owner()
returns table(claimed boolean, message text)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_email text;
  v_confirmed_at timestamptz;
begin
  if auth.uid() is null then
    return query select false, 'Sign in with the authorized account first';
    return;
  end if;

  select lower(u.email), u.email_confirmed_at into v_email, v_confirmed_at
  from auth.users u where u.id = auth.uid();
  if v_confirmed_at is null then
    return query select false, 'Verify your email address before claiming ownership';
    return;
  end if;
  if not exists(select 1 from public.store_owner_authorizations a where a.email = v_email) then
    return query select false, 'This verified account is not on the owner authorization list';
    return;
  end if;

  insert into public.store_owner_claim(singleton, user_id)
  values (true, auth.uid())
  on conflict (singleton) do nothing;
  if found then
    return query select true, 'Ownership claimed for this authorized account';
  elsif exists(select 1 from public.store_owner_claim c where c.user_id = auth.uid()) then
    return query select true, 'This account already owns the store';
  else
    return query select false, 'The store has already been claimed; ownership cannot be claimed again';
  end if;
end;
$$;

revoke all on function public.attribute_verified_referral() from public, anon, authenticated;
revoke all on function public.register_affiliate(text) from public, anon;
revoke all on function public.request_affiliate_payout() from public, anon;
revoke all on function public.get_store_owner_claim_status() from public, anon;
revoke all on function public.claim_store_owner() from public, anon;
grant execute on function public.register_affiliate(text), public.request_affiliate_payout(), public.get_store_owner_claim_status(), public.claim_store_owner() to authenticated;

-- Trusted checkout/payment server only: insert eligible sales after a verified paid webhook.
-- Supabase service_role bypasses RLS; never grant browser roles permission to write sales.
