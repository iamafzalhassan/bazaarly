create table if not exists public.platform_admins (
  user_id uuid primary key references auth.users (id) on delete cascade,
  created_at timestamptz not null default now()
);

alter table public.platform_admins enable row level security;

drop policy if exists platform_admins_self on public.platform_admins;
create policy platform_admins_self on public.platform_admins for select using (user_id = (select auth.uid()));

revoke insert, update, delete on public.platform_admins from anon, authenticated;

create or replace function public.is_platform_admin() returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.platform_admins where user_id = auth.uid());
$$;

create or replace function public.require_platform_admin() returns void language plpgsql stable security definer set search_path = public as $$
begin
  if not public.is_platform_admin() then
    raise exception 'This account is not a Bazaarly platform admin.' using errcode = '42501';
  end if;
end;
$$;

create or replace function public.json_bigint(p_value jsonb) returns bigint language sql immutable as $$
  select case
    when jsonb_typeof(p_value) = 'number' then round((p_value #>> '{}')::numeric)::bigint
    when jsonb_typeof(p_value) = 'string' and (p_value #>> '{}') ~ '^-?[0-9]+(\.[0-9]+)?$' then round((p_value #>> '{}')::numeric)::bigint
    else 0
  end;
$$;

create or replace function public.colombo_today() returns date language sql stable as $$
  select (now() at time zone 'Asia/Colombo')::date;
$$;

create or replace function public.colombo_day_start_ms(p_days_back int) returns bigint language sql stable as $$
  select (extract(epoch from (public.colombo_today() - p_days_back)::timestamp at time zone 'Asia/Colombo') * 1000)::bigint;
$$;

create table if not exists public.shop_accounts (
  shop_id uuid primary key references auth.users (id) on delete cascade,
  status text not null default 'active' check (status in ('active', 'suspended')),
  plan text not null default 'STANDARD',
  monthly_fee_cents bigint not null default 0 check (monthly_fee_cents >= 0),
  paid_until date,
  note text not null default '',
  updated_at timestamptz not null default now()
);

alter table public.shop_accounts enable row level security;

drop policy if exists shop_accounts_admin on public.shop_accounts;

drop policy if exists shop_accounts_own on public.shop_accounts;
create policy shop_accounts_own on public.shop_accounts for select using (shop_id = (select auth.uid()));

revoke all on public.shop_accounts from anon, authenticated;
grant select (shop_id, status, plan, monthly_fee_cents, paid_until) on public.shop_accounts to authenticated;

create table if not exists public.shop_payments (
  id uuid primary key default gen_random_uuid(),
  shop_id uuid not null references auth.users (id) on delete cascade,
  amount_cents bigint not null check (amount_cents > 0),
  months int not null check (months > 0),
  method text not null default 'CASH',
  note text not null default '',
  paid_until date not null,
  request_id uuid unique,
  created_by uuid not null default auth.uid() references auth.users (id),
  created_at timestamptz not null default now()
);

alter table public.shop_payments add column if not exists request_id uuid unique;

create index if not exists shop_payments_shop_idx on public.shop_payments (shop_id, created_at);
create index if not exists shop_payments_created_idx on public.shop_payments (created_at);

alter table public.shop_payments enable row level security;

drop policy if exists shop_payments_admin_read on public.shop_payments;
create policy shop_payments_admin_read on public.shop_payments for select using ((select public.is_platform_admin()));

drop policy if exists shop_payments_own on public.shop_payments;
create policy shop_payments_own on public.shop_payments for select using (shop_id = (select auth.uid()));

revoke insert, update, delete on public.shop_payments from anon, authenticated;

alter table public.devices add column if not exists admin_locked boolean not null default false;

drop policy if exists records_own_shop on public.records;
drop policy if exists devices_own_shop on public.devices;
drop policy if exists devices_admin on public.devices;
drop function if exists public.is_shop_active(uuid);

create or replace function public.is_shop_active() returns boolean language sql stable security definer set search_path = public as $$
  select not exists (select 1 from public.shop_accounts where shop_id = auth.uid() and status = 'suspended');
$$;

create or replace function public.is_device_allowed(p_device text) returns boolean language sql stable security definer set search_path = public as $$
  select not exists (select 1 from public.devices where shop_id = auth.uid() and id = p_device and admin_locked);
$$;

create policy records_own_shop on public.records for all
  using (shop_id = (select auth.uid()) and (select public.is_shop_active()))
  with check (shop_id = (select auth.uid()) and (select public.is_shop_active()) and public.is_device_allowed(device_id));

create policy devices_own_shop on public.devices for all
  using (shop_id = (select auth.uid()) and (select public.is_shop_active()))
  with check (shop_id = (select auth.uid()) and (select public.is_shop_active()));

create policy devices_admin on public.devices for select using ((select public.is_platform_admin()));

revoke update on public.devices from authenticated;
grant update (id, name, revoked, last_seen) on public.devices to authenticated;

create or replace function public.admin_shops() returns table (
  shop_id uuid,
  email text,
  joined_at timestamptz,
  last_sign_in_at timestamptz,
  profile jsonb,
  tablets bigint,
  locked_tablets bigint,
  last_seen timestamptz,
  records bigint,
  sales_30d_cents bigint,
  bills_30d bigint,
  status text,
  plan text,
  monthly_fee_cents bigint,
  paid_until date,
  note text
) language plpgsql stable security definer set search_path = public as $$
declare
  since_ms bigint := public.colombo_day_start_ms(29);
begin
  perform public.require_platform_admin();
  return query
  with tablet_counts as (
    select d.shop_id, count(*) as tablets, count(*) filter (where d.revoked or d.admin_locked) as locked, max(d.last_seen) as last_seen
    from public.devices d group by d.shop_id
  ),
  record_counts as (
    select r.shop_id, count(*) as records from public.records r where not r.deleted group by r.shop_id
  ),
  recent_sales as (
    select r.shop_id,
      sum(case when r.payload->>'kind' = 'sale' then public.json_bigint(r.payload->'total_cents') else -public.json_bigint(r.payload->'total_cents') end) as sales_cents,
      count(*) filter (where r.payload->>'kind' = 'sale') as bills
    from public.records r
    where r.table_name = 'sales' and not r.deleted and public.json_bigint(r.payload->'created_at') >= since_ms
    group by r.shop_id
  )
  select
    u.id,
    u.email::text,
    u.created_at,
    u.last_sign_in_at,
    coalesce(p.payload, '{}'::jsonb),
    coalesce(t.tablets, 0)::bigint,
    coalesce(t.locked, 0)::bigint,
    t.last_seen,
    coalesce(rc.records, 0)::bigint,
    coalesce(s.sales_cents, 0)::bigint,
    coalesce(s.bills, 0)::bigint,
    coalesce(a.status, 'active'),
    coalesce(a.plan, 'STANDARD'),
    coalesce(a.monthly_fee_cents, 0),
    a.paid_until,
    coalesce(a.note, '')
  from auth.users u
  left join public.records p on p.shop_id = u.id and p.table_name = 'settings' and p.id = 'shop_profile'
  left join public.shop_accounts a on a.shop_id = u.id
  left join tablet_counts t on t.shop_id = u.id
  left join record_counts rc on rc.shop_id = u.id
  left join recent_sales s on s.shop_id = u.id
  where not exists (select 1 from public.platform_admins pa where pa.user_id = u.id)
  order by lower(coalesce(nullif(trim(p.payload->>'name'), ''), u.email));
end;
$$;

create or replace function public.admin_shop_sales(p_shop uuid, p_days int) returns table (day date, bills bigint, sales_cents bigint, returns_cents bigint) language plpgsql stable security definer set search_path = public as $$
declare
  since_ms bigint := public.colombo_day_start_ms(greatest(p_days, 1) - 1);
begin
  perform public.require_platform_admin();
  return query
  select
    (to_timestamp(public.json_bigint(r.payload->'created_at') / 1000.0) at time zone 'Asia/Colombo')::date as sale_day,
    count(*) filter (where r.payload->>'kind' = 'sale'),
    coalesce(sum(public.json_bigint(r.payload->'total_cents')) filter (where r.payload->>'kind' = 'sale'), 0)::bigint,
    coalesce(sum(public.json_bigint(r.payload->'total_cents')) filter (where r.payload->>'kind' <> 'sale'), 0)::bigint
  from public.records r
  where r.shop_id = p_shop and r.table_name = 'sales' and not r.deleted and public.json_bigint(r.payload->'created_at') >= since_ms
  group by sale_day
  order by sale_day desc;
end;
$$;

drop function if exists public.admin_record_payment(uuid, bigint, int, text, text);

create or replace function public.admin_record_payment(p_shop uuid, p_amount_cents bigint, p_months int, p_method text, p_note text, p_request_id uuid) returns date language plpgsql security definer set search_path = public as $$
declare
  current_until date;
  next_until date;
  earlier date;
begin
  perform public.require_platform_admin();
  select paid_until into earlier from public.shop_payments where request_id = p_request_id;
  if found then
    return earlier;
  end if;
  if p_amount_cents <= 0 or p_months <= 0 then
    raise exception 'The amount and the months must both be more than zero.' using errcode = '22023';
  end if;
  insert into public.shop_accounts (shop_id) values (p_shop) on conflict (shop_id) do nothing;
  select paid_until into current_until from public.shop_accounts where shop_id = p_shop for update;
  next_until := (greatest(coalesce(current_until, public.colombo_today() - 1), public.colombo_today() - 1) + make_interval(months => p_months))::date;
  update public.shop_accounts set paid_until = next_until, updated_at = now() where shop_id = p_shop;
  insert into public.shop_payments (shop_id, amount_cents, months, method, note, paid_until, request_id) values (p_shop, p_amount_cents, p_months, upper(p_method), upper(p_note), next_until, p_request_id);
  return next_until;
end;
$$;

drop function if exists public.admin_save_account(uuid, text, text, bigint, text);

create or replace function public.admin_save_plan(p_shop uuid, p_plan text, p_monthly_fee_cents bigint, p_note text) returns void language plpgsql security definer set search_path = public as $$
begin
  perform public.require_platform_admin();
  insert into public.shop_accounts (shop_id, plan, monthly_fee_cents, note, updated_at)
  values (p_shop, upper(p_plan), p_monthly_fee_cents, upper(p_note), now())
  on conflict (shop_id) do update set plan = excluded.plan, monthly_fee_cents = excluded.monthly_fee_cents, note = excluded.note, updated_at = now();
end;
$$;

create or replace function public.admin_set_status(p_shop uuid, p_status text) returns void language plpgsql security definer set search_path = public as $$
begin
  perform public.require_platform_admin();
  if p_status not in ('active', 'suspended') then
    raise exception 'Unknown status.' using errcode = '22023';
  end if;
  insert into public.shop_accounts (shop_id, status, updated_at) values (p_shop, p_status, now())
  on conflict (shop_id) do update set status = excluded.status, updated_at = now();
end;
$$;

create or replace function public.admin_set_tablet_lock(p_shop uuid, p_device text, p_locked boolean) returns void language plpgsql security definer set search_path = public as $$
begin
  perform public.require_platform_admin();
  update public.devices set admin_locked = p_locked where shop_id = p_shop and id = p_device;
end;
$$;

revoke all on function public.is_platform_admin() from public, anon;
revoke all on function public.require_platform_admin() from public, anon;
revoke all on function public.is_shop_active() from public, anon;
revoke all on function public.is_device_allowed(text) from public, anon;
revoke all on function public.admin_shops() from public, anon;
revoke all on function public.admin_shop_sales(uuid, int) from public, anon;
revoke all on function public.admin_record_payment(uuid, bigint, int, text, text, uuid) from public, anon;
revoke all on function public.admin_save_plan(uuid, text, bigint, text) from public, anon;
revoke all on function public.admin_set_status(uuid, text) from public, anon;
revoke all on function public.admin_set_tablet_lock(uuid, text, boolean) from public, anon;
grant execute on function public.is_platform_admin() to authenticated;
grant execute on function public.require_platform_admin() to authenticated;
grant execute on function public.is_shop_active() to authenticated;
grant execute on function public.is_device_allowed(text) to authenticated;
grant execute on function public.admin_shops() to authenticated;
grant execute on function public.admin_shop_sales(uuid, int) to authenticated;
grant execute on function public.admin_record_payment(uuid, bigint, int, text, text, uuid) to authenticated;
grant execute on function public.admin_save_plan(uuid, text, bigint, text) to authenticated;
grant execute on function public.admin_set_status(uuid, text) to authenticated;
grant execute on function public.admin_set_tablet_lock(uuid, text, boolean) to authenticated;

insert into public.platform_admins (user_id) select id from auth.users where email = 'ADMIN EMAIL HERE' on conflict (user_id) do nothing;
