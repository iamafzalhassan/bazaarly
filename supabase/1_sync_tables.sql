create table if not exists public.records (
  shop_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  table_name text not null,
  id text not null,
  payload jsonb not null,
  deleted boolean not null default false,
  device_id text not null,
  updated_at timestamptz not null default clock_timestamp(),
  primary key (shop_id, table_name, id)
);

create index if not exists records_shop_updated_idx on public.records (shop_id, updated_at);

create table if not exists public.devices (
  shop_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  id text not null,
  name text not null,
  revoked boolean not null default false,
  last_seen timestamptz not null default clock_timestamp(),
  primary key (shop_id, id)
);

create or replace function public.touch_updated_at() returns trigger language plpgsql as $$
begin
  new.updated_at := clock_timestamp();
  return new;
end;
$$;

drop trigger if exists records_touch on public.records;
create trigger records_touch before insert or update on public.records for each row execute function public.touch_updated_at();

alter table public.records enable row level security;
alter table public.devices enable row level security;

drop policy if exists records_own_shop on public.records;
create policy records_own_shop on public.records for all using (shop_id = auth.uid()) with check (shop_id = auth.uid());

drop policy if exists devices_own_shop on public.devices;
create policy devices_own_shop on public.devices for all using (shop_id = auth.uid()) with check (shop_id = auth.uid());
