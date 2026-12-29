-- ============================================================================
-- PHASE 10J - THE FEE COMES BACK WHEN THE CLIENT CANCELS
-- ============================================================================
-- A professional pays 10 tokens to accept an order. When the CLIENT cancels it
-- before the professional is on the way, the fee actually paid is given back,
-- once. Nothing is given back when the professional cancels, when they were
-- already on the way, or when a subscriber paid nothing.
--
-- APPLY: supabase db push | SQL editor (idempotent).
-- ============================================================================

begin;

alter table public.token_transactions
  drop constraint if exists token_transactions_kind_check;
alter table public.token_transactions
  add constraint token_transactions_kind_check
  check (kind in ('signup_grant', 'accept_fee', 'admin_adjust', 'backfill',
                  'cancel_refund'));

create unique index if not exists token_transactions_refund_once
  on public.token_transactions (order_id) where kind = 'cancel_refund';

create or replace function public.orders_refund_accept_fee()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_fee integer;
begin
  if auth.uid() is distinct from new.client_id then
    return null;
  end if;

  select -t.delta into v_fee
    from public.token_transactions t
   where t.order_id = new.id and t.kind = 'accept_fee';
  if v_fee is null then
    return null;
  end if;

  insert into public.token_transactions (pro_id, order_id, delta, kind)
  values (new.pro_id, new.id, v_fee, 'cancel_refund')
  on conflict do nothing;
  if found then
    update public.professionals
       set tokens = tokens + v_fee
     where id = new.pro_id;
  end if;
  return null;
end;
$$;
revoke all on function public.orders_refund_accept_fee()
  from public, anon, authenticated;

drop trigger if exists orders_refund_accept_fee_trg on public.orders;
create trigger orders_refund_accept_fee_trg
after update of status on public.orders
for each row
when (old.status = 'accepted' and new.status = 'cancelled')
execute function public.orders_refund_accept_fee();

commit;
