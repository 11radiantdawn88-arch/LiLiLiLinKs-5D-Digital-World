/* This Source Code Form is subject to the terms of the Mozilla Public
 * License, v. 2.0. If a copy of the MPL was not distributed with this
 * file, You can obtain one at https://mozilla.org/MPL/2.0/. */
-- Prevent the same eligible commission from being requested again after a payout
-- has been marked paid. Rejected requests release the reserved amount.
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
    where p.affiliate_user_id = v_user and p.status in ('requested', 'processing', 'paid')), 0)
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
revoke all on function public.request_affiliate_payout() from public, anon;
grant execute on function public.request_affiliate_payout() to authenticated;
