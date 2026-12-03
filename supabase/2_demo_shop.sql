create temp table demo_settings (owner_email text not null);
insert into demo_settings values ('SHOP EMAIL HERE');

create extension if not exists pgcrypto with schema extensions;

create temp table demo_shop (id uuid not null);
insert into demo_shop select u.id from auth.users u join demo_settings s on lower(u.email) = lower(trim(s.owner_email));

do $$
begin
  if not exists (select 1 from demo_shop) then
    raise exception 'No Supabase user has the email in demo_settings. Sign up from the tablet first (Welcome > Start a New Shop), put that email on line 2, then run this file again.';
  end if;
end $$;

delete from public.records r using demo_shop s where r.shop_id = s.id and r.device_id = 'demo-seed';

create temp table demo_seq (n int not null);
insert into demo_seq values (0);

create or replace function pg_temp.ms(days_ago int, hh int default 10, mm int default 0) returns bigint language sql as $f$
  select (extract(epoch from ((date_trunc('day', now() at time zone 'Asia/Colombo') - make_interval(days => days_ago) + make_interval(hours => hh, mins => mm)) at time zone 'Asia/Colombo')) * 1000)::bigint
$f$;

create or replace function pg_temp.put(tbl text, rid text, body jsonb) returns void language sql as $f$
  insert into public.records (shop_id, table_name, id, payload, deleted, device_id)
  select s.id, tbl, rid, case when tbl = 'settings' then body else body || jsonb_build_object('id', rid) end, false, 'demo-seed' from demo_shop s
  on conflict (shop_id, table_name, id) do update set payload = excluded.payload, deleted = false, device_id = excluded.device_id
$f$;

create or replace function pg_temp.unit(unit_name text, factor int, retail bigint, wholesale bigint, minimum bigint, cost bigint) returns jsonb language sql as $f$
  select jsonb_build_object('name', unit_name, 'factor', factor, 'retailCents', retail, 'wholesaleCents', wholesale, 'minCents', minimum, 'costCents', cost)
$f$;

create or replace function pg_temp.next_number() returns text language sql as $f$
  update demo_seq set n = n + 1 returning 'BZ-Z-' || lpad(n::text, 4, '0')
$f$;

create or replace function pg_temp.pin_hash(pin text, salt text) returns text language plpgsql as $f$
declare
  v_digest bytea := convert_to(salt || pin, 'UTF8');
begin
  for i in 1..10000 loop
    v_digest := extensions.digest(v_digest, 'sha256');
  end loop;
  return salt || ':' || translate(encode(v_digest, 'base64'), '+/', '-_');
end $f$;

create temp table demo_items (
  k text primary key,
  id text not null default gen_random_uuid()::text,
  name text not null,
  code text not null,
  is_decimal boolean not null default false,
  vat_exempt boolean not null default false,
  tracks boolean not null default false,
  grp text not null default '',
  reorder bigint not null default 0,
  archived boolean not null default false,
  units jsonb not null,
  shop_milli bigint not null default 0,
  godown_milli bigint not null default 0
);

insert into demo_items (k, name, code, is_decimal, vat_exempt, tracks, grp, reorder, archived, units, shop_milli, godown_milli) values
('a15', 'SAMSUNG GALAXY A15 128GB', '100001', false, false, true, '', 3000, false, jsonb_build_array(pg_temp.unit('PCS', 1, 5499000, 5299000, 5199000, 4950000)), 4000, 0),
('redmi', 'REDMI 13C 128GB', '100002', false, false, true, '', 3000, false, jsonb_build_array(pg_temp.unit('PCS', 1, 3899000, 3749000, 3699000, 3500000)), 3000, 0),
('nokia', 'NOKIA 105 DUAL SIM', '100003', false, false, true, '', 5000, false, jsonb_build_array(pg_temp.unit('PCS', 1, 649000, 599000, 580000, 520000)), 15000, 0),
('cable', 'USB C CABLE 1M', '100004', false, false, false, '', 30000, false, jsonb_build_array(pg_temp.unit('PCS', 1, 75000, 55000, 50000, 30000), pg_temp.unit('BOX', 20, 1300000, 1000000, 950000, 600000)), 120000, 200000),
('charger', 'FAST CHARGER 25W', '100005', false, false, false, '', 10000, false, jsonb_build_array(pg_temp.unit('PCS', 1, 295000, 250000, 240000, 180000)), 40000, 0),
('cover', 'BACK COVER GALAXY A15', '100006', false, false, false, '', 0, false, jsonb_build_array(pg_temp.unit('PCS', 1, 120000, 90000, 85000, 55000)), 0, 0),
('oldcharger', 'CHARGER 10W OLD MODEL', '100007', false, false, false, '', 0, true, jsonb_build_array(pg_temp.unit('PCS', 1, 90000, 70000, 65000, 50000)), 0, 0),
('tee_s', 'COTTON T-SHIRT BLACK S', '200001', false, false, false, 'tee', 6000, false, jsonb_build_array(pg_temp.unit('PCS', 1, 150000, 110000, 100000, 70000), pg_temp.unit('DOZEN', 12, 1600000, 1250000, 1200000, 840000)), 36000, 48000),
('tee_m', 'COTTON T-SHIRT BLACK M', '200002', false, false, false, 'tee', 6000, false, jsonb_build_array(pg_temp.unit('PCS', 1, 150000, 110000, 100000, 70000), pg_temp.unit('DOZEN', 12, 1600000, 1250000, 1200000, 840000)), 24000, 48000),
('tee_l', 'COTTON T-SHIRT BLACK L', '200003', false, false, false, 'tee', 6000, false, jsonb_build_array(pg_temp.unit('PCS', 1, 150000, 110000, 100000, 70000), pg_temp.unit('DOZEN', 12, 1600000, 1250000, 1200000, 840000)), 36000, 48000),
('tee_xl', 'COTTON T-SHIRT BLACK XL', '200004', false, false, false, 'tee', 6000, false, jsonb_build_array(pg_temp.unit('PCS', 1, 160000, 120000, 110000, 75000), pg_temp.unit('DOZEN', 12, 1700000, 1350000, 1300000, 900000)), 18000, 24000),
('chilli', 'CHILLI POWDER', '300001', true, true, false, '', 20000, false, jsonb_build_array(pg_temp.unit('KG', 1, 180000, 160000, 155000, 130000), pg_temp.unit('SACK', 25, 4300000, 3900000, 3800000, 3250000)), 80000, 250000),
('turmeric', 'TURMERIC POWDER', '300002', true, true, false, '', 10000, false, jsonb_build_array(pg_temp.unit('KG', 1, 220000, 200000, 190000, 160000)), 40000, 0),
('pepper', 'BLACK PEPPER', '300003', true, true, false, '', 30000, false, jsonb_build_array(pg_temp.unit('KG', 1, 380000, 350000, 340000, 300000)), 25000, 0),
('rice', 'KEERI SAMBA RICE', '300004', true, true, false, '', 50000, false, jsonb_build_array(pg_temp.unit('KG', 1, 32000, 29000, 28500, 26000), pg_temp.unit('SACK', 25, 780000, 720000, 700000, 650000)), 200000, 500000),
('saree', 'COTTON SAREE MATERIAL', '400001', true, false, false, '', 50000, false, jsonb_build_array(pg_temp.unit('METER', 1, 85000, 70000, 65000, 50000)), 300000, 0),
('wire', 'CABLE 2.5MM TWIN', '500001', true, false, false, '', 100000, false, jsonb_build_array(pg_temp.unit('METER', 1, 42000, 36000, 35000, 28000), pg_temp.unit('COIL', 100, 3900000, 3400000, 3300000, 2800000)), 500000, 1000000),
('pipe', 'PVC PIPE 1/2 INCH', '500002', false, false, false, '', 20000, false, jsonb_build_array(pg_temp.unit('LENGTH', 1, 85000, 72000, 70000, 60000)), 60000, 0),
('paper', 'A4 PAPER 80GSM', '600001', false, false, false, '', 20000, false, jsonb_build_array(pg_temp.unit('REAM', 1, 210000, 190000, 185000, 165000), pg_temp.unit('BOX', 5, 1020000, 930000, 900000, 825000)), 50000, 100000),
('panadol', 'PANADOL 500MG', '700001', false, true, false, '', 50000, false, jsonb_build_array(pg_temp.unit('CARD', 1, 4800, 4500, 4400, 3800), pg_temp.unit('BOX', 10, 46000, 43000, 42000, 38000)), 200000, 0),
('soap', 'SUNLIGHT SOAP 110G', '700002', false, false, false, '', 24000, false, jsonb_build_array(pg_temp.unit('PCS', 1, 15000, 13500, 13000, 11500), pg_temp.unit('CARTON', 72, 1050000, 950000, 930000, 828000)), 144000, 0);

update demo_items i set grp = g.gid from (select x.grp, gen_random_uuid()::text as gid from (select distinct grp from demo_items where grp <> '') x) g where i.grp = g.grp;

create or replace function pg_temp.item_json(item_key text) returns jsonb language sql as $f$
  select jsonb_build_object('isArchived', archived, 'isDecimal', is_decimal, 'isVatExempt', vat_exempt, 'tracksSerials', tracks, 'reorderMilli', reorder, 'code', code, 'groupId', grp, 'id', id, 'name', name, 'units', units) from demo_items where k = item_key
$f$;

create or replace function pg_temp.cart_line(item_key text, qty bigint) returns jsonb language sql as $f$
  select jsonb_build_object('isPriceOverridden', false, 'qtyMilli', qty, 'unitPriceCents', (units -> 0 ->> 'retailCents')::bigint, 'warrantyMonths', 0, 'description', name, 'note', '', 'serials', '[]'::jsonb, 'item', pg_temp.item_json(item_key), 'unit', units -> 0) from demo_items where k = item_key
$f$;

create or replace function pg_temp.move(item_key text, qty bigint, reason text, location text, at bigint) returns void language sql as $f$
  select pg_temp.put('stock_movements', gen_random_uuid()::text, jsonb_build_object('item_id', id, 'qty_milli', qty, 'reason', reason, 'location', location, 'created_at', at)) from demo_items where k = item_key
$f$;

create temp table demo_customers (k text primary key, id text not null default gen_random_uuid()::text, name text not null, phone text not null, tier text not null, credit_limit bigint not null, address text not null, archived boolean not null default false);

insert into demo_customers (k, name, phone, tier, credit_limit, address, archived) values
('rizwan', 'RIZWAN TRADERS', '0771234567', 'wholesale', 50000000, 'KANDY', false),
('perera', 'PERERA TEXTILES', '0712345678', 'wholesale', 25000000, 'GALLE', false),
('fathima', 'FATHIMA STORES', '0759876543', 'retail', 10000000, 'NEGOMBO', false),
('kumar', 'KUMAR MOBILE CENTRE', '0761112233', 'wholesale', 100000000, 'JAFFNA', false),
('silva', 'SILVA HARDWARE', '0723334455', 'wholesale', 30000000, 'KURUNEGALA', false),
('nimal', 'NIMAL PERERA', '0704445566', 'retail', 0, '', false),
('oldlanka', 'LANKA GENERAL STORES', '0115556677', 'wholesale', 0, 'MATARA', true);

create temp table demo_suppliers (k text primary key, id text not null default gen_random_uuid()::text, name text not null, phone text not null);

insert into demo_suppliers (k, name, phone) values
('mobile', 'NEW LANKA MOBILE IMPORTS', '0112345678'),
('spice', 'SPICE GARDEN WHOLESALE', '0113456789'),
('textile', 'COLOMBO TEXTILE MILLS', '0114567890'),
('consign', 'CITY ACCESSORIES', '0775556677');

create or replace function pg_temp.sell(days_ago int, hh int, mm int, cust_key text, method text, staff text, lines jsonb, discount_percent int default 0, reference text default '', tenders jsonb default null, sale_note text default '') returns text language plpgsql as $f$
declare
  v_sale text := gen_random_uuid()::text;
  v_number text := pg_temp.next_number();
  v_at bigint := pg_temp.ms(days_ago, hh, mm);
  v_customer_id text;
  v_customer_name text := '';
  v_tier text := 'retail';
  v_line jsonb;
  v_item record;
  v_unit jsonb;
  v_index int := 0;
  v_qty bigint;
  v_price bigint;
  v_amount bigint;
  v_base bigint;
  v_subtotal bigint := 0;
  v_taxable bigint := 0;
  v_discount bigint := 0;
  v_total bigint;
  v_vat bigint;
  v_tendered bigint;
  v_serial text;
  v_consign text;
  v_tenders jsonb;
  v_tender jsonb;
  v_pays bigint[] := '{}';
  v_pay bigint;
  v_paid bigint := 0;
  v_change bigint;
  v_last_cash int := 0;
  v_position int;
  v_cheque text;
begin
  if cust_key is not null then
    select id, name, tier into v_customer_id, v_customer_name, v_tier from demo_customers where k = cust_key;
  end if;
  for v_line in select value from jsonb_array_elements(lines) loop
    select * into v_item from demo_items where k = v_line ->> 'k';
    v_unit := v_item.units -> coalesce((v_line ->> 'u')::int, 0);
    v_qty := (v_line ->> 'q')::bigint;
    v_price := case when v_tier = 'wholesale' then (v_unit ->> 'wholesaleCents')::bigint else (v_unit ->> 'retailCents')::bigint end;
    v_amount := (v_qty * v_price + 500) / 1000;
    v_base := v_qty * (v_unit ->> 'factor')::bigint;
    v_subtotal := v_subtotal + v_amount;
    if not v_item.vat_exempt then v_taxable := v_taxable + v_amount; end if;
    perform pg_temp.put('sale_lines', gen_random_uuid()::text, jsonb_build_object('sale_id', v_sale, 'line_no', v_index, 'item_id', v_item.id, 'description', v_item.name, 'unit_name', v_unit ->> 'name', 'factor', (v_unit ->> 'factor')::int, 'qty_milli', v_qty, 'unit_price_cents', v_price, 'amount_cents', v_amount, 'note', '', 'cost_cents', (v_unit ->> 'costCents')::bigint));
    perform pg_temp.move(v_item.k, -v_base, 'sale', 'shop', v_at);
    for v_serial in select value from jsonb_array_elements_text(coalesce(v_line -> 'serials', '[]'::jsonb)) loop
      perform pg_temp.put('serials', gen_random_uuid()::text, jsonb_build_object('item_id', v_item.id, 'serial', v_serial, 'sale_id', v_sale, 'warranty_months', 12, 'created_at', v_at));
    end loop;
    if v_item.k = 'cover' then
      select id into v_consign from demo_suppliers where k = 'consign';
      perform pg_temp.put('consignments', gen_random_uuid()::text, jsonb_build_object('item_id', v_item.id, 'supplier_id', v_consign, 'qty_milli', -v_base, 'unit_cost_cents', 55000, 'created_at', v_at));
      perform pg_temp.put('supplier_entries', gen_random_uuid()::text, jsonb_build_object('supplier_id', v_consign, 'kind', 'purchase', 'amount_cents', (v_base * 55000 + 500) / 1000, 'note', 'CONSIGNMENT SOLD ' || v_number, 'created_at', v_at));
    end if;
    v_index := v_index + 1;
  end loop;
  if discount_percent > 0 then v_discount := (v_subtotal * discount_percent / 100) / 1000 * 1000; end if;
  v_total := v_subtotal - v_discount;
  v_vat := case when v_subtotal = 0 then 0 else (((v_taxable * v_total + v_subtotal / 2) / v_subtotal) * 18 + 59) / 118 end;
  v_tenders := coalesce(tenders, jsonb_build_array(jsonb_build_object('m', method, 'ref', reference)));
  v_position := 0;
  for v_tender in select value from jsonb_array_elements(v_tenders) loop
    v_position := v_position + 1;
    if v_tender ->> 'm' = 'cash' then v_last_cash := v_position; end if;
    if v_tender -> 'a' is not null then
      v_pay := (v_tender ->> 'a')::bigint;
    else
      v_pay := greatest(v_total - v_paid, 0);
      if v_tender ->> 'm' = 'cash' then v_pay := ((v_pay + 99999) / 100000) * 100000; end if;
    end if;
    v_pays := v_pays || v_pay;
    v_paid := v_paid + v_pay;
  end loop;
  v_tendered := v_paid;
  v_change := greatest(v_paid - v_total, 0);
  perform pg_temp.put('sales', v_sale, jsonb_build_object('number', v_number, 'tier', v_tier, 'subtotal_cents', v_subtotal, 'discount_cents', v_discount, 'total_cents', v_total, 'tendered_cents', v_tendered, 'change_cents', v_change, 'created_at', v_at, 'customer_id', v_customer_id, 'customer_name', v_customer_name, 'kind', 'sale', 'original_sale_id', null, 'note', sale_note, 'staff_name', staff, 'vat_cents', v_vat));
  v_position := 0;
  for v_tender in select value from jsonb_array_elements(v_tenders) loop
    v_position := v_position + 1;
    v_pay := v_pays[v_position] - case when v_position = v_last_cash then v_change else 0 end;
    if v_pay = 0 then continue; end if;
    perform pg_temp.put('payments', gen_random_uuid()::text, jsonb_build_object('sale_id', v_sale, 'customer_id', v_customer_id, 'method', v_tender ->> 'm', 'amount_cents', v_pay, 'reference', case when v_tender ->> 'm' = 'cheque' then (v_tender ->> 'bank') || ' ' || (v_tender ->> 'no') else coalesce(v_tender ->> 'ref', '') end, 'created_at', v_at));
    if v_tender ->> 'm' = 'cheque' then
      v_cheque := gen_random_uuid()::text;
      perform pg_temp.put('cheques', v_cheque, jsonb_build_object('customer_id', v_customer_id, 'customer_name', v_customer_name, 'number', v_tender ->> 'no', 'bank', v_tender ->> 'bank', 'cheque_date', pg_temp.ms(coalesce((v_tender ->> 'days')::int, days_ago)), 'amount_cents', v_pays[v_position], 'sale_id', v_sale, 'created_at', v_at));
      perform pg_temp.put('cheque_events', gen_random_uuid()::text, jsonb_build_object('cheque_id', v_cheque, 'status', 'holding', 'created_at', v_at));
    end if;
    if v_tender ->> 'm' = 'credit' then
      perform pg_temp.put('customer_entries', gen_random_uuid()::text, jsonb_build_object('customer_id', v_customer_id, 'kind', 'creditSale', 'amount_cents', v_pay, 'note', v_number, 'sale_id', v_sale, 'cheque_id', null, 'created_at', v_at));
    end if;
  end loop;
  return v_sale;
end $f$;

create or replace function pg_temp.give_back(original_sale text, days_ago int, hh int, lines jsonb, refund_method text default 'cash', reference text default '', sale_note text default 'CUSTOMER CHANGED MIND') returns text language plpgsql as $f$
declare
  v_sale text := gen_random_uuid()::text;
  v_number text := pg_temp.next_number();
  v_at bigint := pg_temp.ms(days_ago, hh, 0);
  v_original jsonb;
  v_tier text;
  v_customer_id text;
  v_line jsonb;
  v_item record;
  v_unit jsonb;
  v_index int := 0;
  v_qty bigint;
  v_price bigint;
  v_amount bigint;
  v_total bigint := 0;
  v_taxable bigint := 0;
  v_serial text;
  v_consign text;
  v_back bigint;
begin
  select r.payload into v_original from public.records r join demo_shop s on r.shop_id = s.id where r.table_name = 'sales' and r.id = original_sale;
  v_tier := v_original ->> 'tier';
  v_customer_id := v_original ->> 'customer_id';
  for v_line in select value from jsonb_array_elements(lines) loop
    select * into v_item from demo_items where k = v_line ->> 'k';
    v_unit := v_item.units -> coalesce((v_line ->> 'u')::int, 0);
    v_qty := (v_line ->> 'q')::bigint;
    v_price := case when v_tier = 'wholesale' then (v_unit ->> 'wholesaleCents')::bigint else (v_unit ->> 'retailCents')::bigint end;
    v_amount := (v_qty * v_price + 500) / 1000;
    v_total := v_total + v_amount;
    if not v_item.vat_exempt then v_taxable := v_taxable + v_amount; end if;
    perform pg_temp.put('sale_lines', gen_random_uuid()::text, jsonb_build_object('sale_id', v_sale, 'line_no', v_index, 'item_id', v_item.id, 'description', v_item.name, 'unit_name', v_unit ->> 'name', 'factor', (v_unit ->> 'factor')::int, 'qty_milli', v_qty, 'unit_price_cents', v_price, 'amount_cents', v_amount, 'note', '', 'cost_cents', (v_unit ->> 'costCents')::bigint));
    perform pg_temp.move(v_item.k, v_qty * (v_unit ->> 'factor')::bigint, 'saleReturn', 'shop', v_at);
    for v_serial in select value from jsonb_array_elements_text(coalesce(v_line -> 'serials', '[]'::jsonb)) loop
      perform pg_temp.put('serials', gen_random_uuid()::text, jsonb_build_object('item_id', v_item.id, 'serial', v_serial, 'sale_id', v_sale, 'warranty_months', -1, 'created_at', v_at));
    end loop;
    if v_item.k = 'cover' then
      select id into v_consign from demo_suppliers where k = 'consign';
      v_back := v_qty * (v_unit ->> 'factor')::bigint;
      perform pg_temp.put('consignments', gen_random_uuid()::text, jsonb_build_object('item_id', v_item.id, 'supplier_id', v_consign, 'qty_milli', v_back, 'unit_cost_cents', 55000, 'created_at', v_at));
      perform pg_temp.put('supplier_entries', gen_random_uuid()::text, jsonb_build_object('supplier_id', v_consign, 'kind', 'adjustment', 'amount_cents', -((v_back * 55000 + 500) / 1000), 'note', 'CONSIGNMENT RETURNED ' || v_number, 'created_at', v_at));
    end if;
    v_index := v_index + 1;
  end loop;
  perform pg_temp.put('sales', v_sale, jsonb_build_object('number', v_number, 'tier', v_tier, 'subtotal_cents', v_total, 'discount_cents', 0, 'total_cents', v_total, 'tendered_cents', v_total, 'change_cents', 0, 'created_at', v_at, 'customer_id', v_customer_id, 'customer_name', coalesce(v_original ->> 'customer_name', ''), 'kind', 'saleReturn', 'original_sale_id', original_sale, 'note', sale_note, 'staff_name', 'NUWAN', 'vat_cents', (v_taxable * 18 + 59) / 118));
  perform pg_temp.put('payments', gen_random_uuid()::text, jsonb_build_object('sale_id', v_sale, 'customer_id', v_customer_id, 'method', refund_method, 'amount_cents', -v_total, 'reference', reference, 'created_at', v_at));
  if refund_method = 'credit' and v_customer_id is not null then
    perform pg_temp.put('customer_entries', gen_random_uuid()::text, jsonb_build_object('customer_id', v_customer_id, 'kind', 'saleReturn', 'amount_cents', -v_total, 'note', v_number, 'sale_id', v_sale, 'cheque_id', null, 'created_at', v_at));
  end if;
  return v_sale;
end $f$;

create or replace function pg_temp.number_of(target text) returns text language sql as $f$
  select r.payload ->> 'number' from public.records r join demo_shop s on r.shop_id = s.id where r.table_name = 'sales' and r.id = target
$f$;

select pg_temp.put('settings', 'shop_profile', jsonb_build_object(
  'ssclThresholdCents', 3600000000,
  'vatThresholdCents', 6000000000,
  'addressBuilding', 'GROUND FLOOR',
  'addressCity', 'COLOMBO 11',
  'addressNo', '125',
  'addressStreet', 'MAIN STREET',
  'invoicePrefix', 'BZ',
  'name', 'BAZAARLY DEMO TRADERS',
  'tin', '114567890',
  'vatNumber', '114567890-7000',
  'phones', jsonb_build_array('0112345678', '0771234567'),
  'tradePacks', jsonb_build_array('weight', 'length', 'sizeColour', 'serialWarranty', 'expiryBatch', 'delivery', 'repairs'),
  'taxMode', 'vat'
));

select pg_temp.put('items', id, jsonb_build_object('name', name, 'code', code, 'is_decimal', is_decimal, 'units', units, 'created_at', pg_temp.ms(60), 'updated_at', pg_temp.ms(60), 'reorder_milli', reorder, 'is_archived', archived, 'is_vat_exempt', vat_exempt, 'group_id', grp, 'tracks_serials', tracks)) from demo_items;

select pg_temp.move(k, shop_milli, 'opening', 'shop', pg_temp.ms(45, 8)) from demo_items where shop_milli > 0;
select pg_temp.move(k, godown_milli, 'opening', 'godown', pg_temp.ms(45, 8)) from demo_items where godown_milli > 0;
select pg_temp.move('rice', -100000, 'transfer', 'godown', pg_temp.ms(10, 8));
select pg_temp.move('rice', 100000, 'transfer', 'shop', pg_temp.ms(10, 8));
select pg_temp.move('cable', -5000, 'adjustment', 'shop', pg_temp.ms(7, 18));

select pg_temp.put('batches', gen_random_uuid()::text, jsonb_build_object('item_id', id, 'batch', 'PN2405', 'expiry_date', pg_temp.ms(-10), 'qty_milli', 38000, 'created_at', pg_temp.ms(45, 8))) from demo_items where k = 'panadol';
select pg_temp.put('batches', gen_random_uuid()::text, jsonb_build_object('item_id', id, 'batch', 'PN2511', 'expiry_date', pg_temp.ms(-400), 'qty_milli', 140000, 'created_at', pg_temp.ms(45, 8))) from demo_items where k = 'panadol';
select pg_temp.put('batches', gen_random_uuid()::text, jsonb_build_object('item_id', id, 'batch', 'SL0925', 'expiry_date', pg_temp.ms(-200), 'qty_milli', 69000, 'created_at', pg_temp.ms(45, 8))) from demo_items where k = 'soap';

select pg_temp.put('customers', id, jsonb_build_object('name', name, 'phone', phone, 'tier', tier, 'credit_limit_cents', credit_limit, 'created_at', pg_temp.ms(90), 'updated_at', pg_temp.ms(90), 'is_archived', archived, 'address', address)) from demo_customers;
select pg_temp.put('customer_entries', gen_random_uuid()::text, jsonb_build_object('customer_id', id, 'kind', 'opening', 'amount_cents', 1500000, 'note', 'OPENING BALANCE', 'sale_id', null, 'cheque_id', null, 'created_at', pg_temp.ms(40))) from demo_customers where k = 'rizwan';
select pg_temp.put('customer_entries', gen_random_uuid()::text, jsonb_build_object('customer_id', id, 'kind', 'opening', 'amount_cents', 4200000, 'note', 'OPENING BALANCE', 'sale_id', null, 'cheque_id', null, 'created_at', pg_temp.ms(70))) from demo_customers where k = 'silva';
select pg_temp.put('customer_entries', gen_random_uuid()::text, jsonb_build_object('customer_id', id, 'kind', 'opening', 'amount_cents', 800000, 'note', 'OPENING BALANCE', 'sale_id', null, 'cheque_id', null, 'created_at', pg_temp.ms(95))) from demo_customers where k = 'oldlanka';

select pg_temp.put('suppliers', id, jsonb_build_object('name', name, 'phone', phone, 'is_archived', false, 'created_at', pg_temp.ms(90))) from demo_suppliers;
select pg_temp.put('supplier_entries', gen_random_uuid()::text, jsonb_build_object('supplier_id', id, 'kind', 'opening', 'amount_cents', 8500000, 'note', 'OPENING BALANCE', 'created_at', pg_temp.ms(60))) from demo_suppliers where k = 'spice';
select pg_temp.put('supplier_entries', gen_random_uuid()::text, jsonb_build_object('supplier_id', id, 'kind', 'opening', 'amount_cents', 12000000, 'note', 'OPENING BALANCE', 'created_at', pg_temp.ms(60))) from demo_suppliers where k = 'textile';

do $$
declare
  v_mobile text := (select id from demo_suppliers where k = 'mobile');
  v_spice text := (select id from demo_suppliers where k = 'spice');
  v_textile text := (select id from demo_suppliers where k = 'textile');
  v_consign text := (select id from demo_suppliers where k = 'consign');
  v_purchase text;
  v_line text;
begin
  v_purchase := gen_random_uuid()::text;
  perform pg_temp.put('purchases', v_purchase, jsonb_build_object('supplier_id', v_mobile, 'invoice_no', 'NLM-2231', 'total_cents', 42250000, 'note', '', 'created_at', pg_temp.ms(12, 11)));
  perform pg_temp.put('purchase_lines', gen_random_uuid()::text, jsonb_build_object('purchase_id', v_purchase, 'line_no', 1, 'item_id', (select id from demo_items where k = 'a15'), 'unit_name', 'PCS', 'factor', 1, 'qty_milli', 5000, 'unit_cost_cents', 4950000));
  perform pg_temp.put('purchase_lines', gen_random_uuid()::text, jsonb_build_object('purchase_id', v_purchase, 'line_no', 2, 'item_id', (select id from demo_items where k = 'redmi'), 'unit_name', 'PCS', 'factor', 1, 'qty_milli', 5000, 'unit_cost_cents', 3500000));
  perform pg_temp.move('a15', 5000, 'purchase', 'shop', pg_temp.ms(12, 11));
  perform pg_temp.move('redmi', 5000, 'purchase', 'shop', pg_temp.ms(12, 11));
  perform pg_temp.put('supplier_entries', gen_random_uuid()::text, jsonb_build_object('supplier_id', v_mobile, 'kind', 'purchase', 'amount_cents', 42250000, 'note', 'INVOICE NLM-2231', 'created_at', pg_temp.ms(12, 11)));

  v_purchase := gen_random_uuid()::text;
  perform pg_temp.put('purchases', v_purchase, jsonb_build_object('supplier_id', v_consign, 'invoice_no', 'CA-0042', 'total_cents', 3300000, 'note', 'ON CONSIGNMENT', 'created_at', pg_temp.ms(32, 10)));
  perform pg_temp.put('purchase_lines', gen_random_uuid()::text, jsonb_build_object('purchase_id', v_purchase, 'line_no', 1, 'item_id', (select id from demo_items where k = 'cover'), 'unit_name', 'PCS', 'factor', 1, 'qty_milli', 60000, 'unit_cost_cents', 55000));
  perform pg_temp.move('cover', 60000, 'purchase', 'shop', pg_temp.ms(32, 10));
  perform pg_temp.put('consignments', gen_random_uuid()::text, jsonb_build_object('item_id', (select id from demo_items where k = 'cover'), 'supplier_id', v_consign, 'qty_milli', 60000, 'unit_cost_cents', 55000, 'created_at', pg_temp.ms(32, 10)));

  v_purchase := gen_random_uuid()::text;
  perform pg_temp.put('purchases', v_purchase, jsonb_build_object('supplier_id', v_spice, 'invoice_no', 'SG-7781', 'total_cents', 21500000, 'note', '', 'created_at', pg_temp.ms(5, 9)));
  perform pg_temp.put('purchase_lines', gen_random_uuid()::text, jsonb_build_object('purchase_id', v_purchase, 'line_no', 1, 'item_id', (select id from demo_items where k = 'chilli'), 'unit_name', 'SACK', 'factor', 25, 'qty_milli', 2000, 'unit_cost_cents', 3250000));
  perform pg_temp.put('purchase_lines', gen_random_uuid()::text, jsonb_build_object('purchase_id', v_purchase, 'line_no', 2, 'item_id', (select id from demo_items where k = 'pepper'), 'unit_name', 'KG', 'factor', 1, 'qty_milli', 50000, 'unit_cost_cents', 300000));
  perform pg_temp.move('chilli', 50000, 'purchase', 'godown', pg_temp.ms(5, 9));
  perform pg_temp.move('pepper', 50000, 'purchase', 'shop', pg_temp.ms(5, 9));
  perform pg_temp.put('supplier_entries', gen_random_uuid()::text, jsonb_build_object('supplier_id', v_spice, 'kind', 'purchase', 'amount_cents', 21500000, 'note', 'INVOICE SG-7781', 'created_at', pg_temp.ms(5, 9)));

  v_purchase := gen_random_uuid()::text;
  v_line := gen_random_uuid()::text;
  perform pg_temp.put('purchases', v_purchase, jsonb_build_object('supplier_id', v_spice, 'invoice_no', 'SG-7795', 'total_cents', 760000, 'note', '', 'created_at', pg_temp.ms(3, 9)));
  perform pg_temp.put('purchase_lines', v_line, jsonb_build_object('purchase_id', v_purchase, 'line_no', 1, 'item_id', (select id from demo_items where k = 'panadol'), 'unit_name', 'BOX', 'factor', 10, 'qty_milli', 20000, 'unit_cost_cents', 38000));
  perform pg_temp.put('batches', v_line, jsonb_build_object('item_id', (select id from demo_items where k = 'panadol'), 'batch', 'PN2602', 'expiry_date', pg_temp.ms(-540), 'qty_milli', 200000, 'created_at', pg_temp.ms(3, 9)));
  perform pg_temp.move('panadol', 200000, 'purchase', 'shop', pg_temp.ms(3, 9));
  perform pg_temp.put('supplier_entries', gen_random_uuid()::text, jsonb_build_object('supplier_id', v_spice, 'kind', 'purchase', 'amount_cents', 760000, 'note', 'INVOICE SG-7795', 'created_at', pg_temp.ms(3, 9)));

  perform pg_temp.put('supplier_entries', gen_random_uuid()::text, jsonb_build_object('supplier_id', v_spice, 'kind', 'paidOut', 'amount_cents', -5000000, 'note', 'CASH', 'created_at', pg_temp.ms(2, 16)));
  perform pg_temp.put('supplier_entries', gen_random_uuid()::text, jsonb_build_object('supplier_id', v_spice, 'kind', 'paidOut', 'amount_cents', -3000000, 'note', 'CHEQUE SAMPATH 000449', 'created_at', pg_temp.ms(4, 15)));
  perform pg_temp.put('supplier_entries', gen_random_uuid()::text, jsonb_build_object('supplier_id', v_mobile, 'kind', 'paidOut', 'amount_cents', -20000000, 'note', 'CHEQUE COMMERCIAL BANK 000451', 'created_at', pg_temp.ms(1, 15)));
  perform pg_temp.put('supplier_entries', gen_random_uuid()::text, jsonb_build_object('supplier_id', v_textile, 'kind', 'paidOut', 'amount_cents', -7500000, 'note', 'CHEQUE HNB 000447', 'created_at', pg_temp.ms(18, 15)));

  v_line := gen_random_uuid()::text;
  perform pg_temp.put('issued_cheques', v_line, jsonb_build_object('supplier_id', v_mobile, 'customer_name', 'NEW LANKA MOBILE IMPORTS', 'number', '000451', 'bank', 'COMMERCIAL BANK', 'cheque_date', pg_temp.ms(-2), 'amount_cents', 20000000, 'status', 'issued', 'created_at', pg_temp.ms(1, 15), 'updated_at', pg_temp.ms(1, 15)));
  perform pg_temp.put('issued_cheque_events', gen_random_uuid()::text, jsonb_build_object('cheque_id', v_line, 'status', 'issued', 'created_at', pg_temp.ms(1, 15)));

  v_line := gen_random_uuid()::text;
  perform pg_temp.put('issued_cheques', v_line, jsonb_build_object('supplier_id', v_spice, 'customer_name', 'SPICE GARDEN WHOLESALE', 'number', '000449', 'bank', 'SAMPATH', 'cheque_date', pg_temp.ms(1), 'amount_cents', 3000000, 'status', 'issued', 'created_at', pg_temp.ms(4, 15), 'updated_at', pg_temp.ms(4, 15)));
  perform pg_temp.put('issued_cheque_events', gen_random_uuid()::text, jsonb_build_object('cheque_id', v_line, 'status', 'issued', 'created_at', pg_temp.ms(4, 15)));
  perform pg_temp.put('issued_cheque_events', gen_random_uuid()::text, jsonb_build_object('cheque_id', v_line, 'status', 'presented', 'created_at', pg_temp.ms(1, 10)));

  v_line := gen_random_uuid()::text;
  perform pg_temp.put('issued_cheques', v_line, jsonb_build_object('supplier_id', v_textile, 'customer_name', 'COLOMBO TEXTILE MILLS', 'number', '000447', 'bank', 'HNB', 'cheque_date', pg_temp.ms(10), 'amount_cents', 7500000, 'status', 'issued', 'created_at', pg_temp.ms(18, 15), 'updated_at', pg_temp.ms(18, 15)));
  perform pg_temp.put('issued_cheque_events', gen_random_uuid()::text, jsonb_build_object('cheque_id', v_line, 'status', 'issued', 'created_at', pg_temp.ms(18, 15)));
  perform pg_temp.put('issued_cheque_events', gen_random_uuid()::text, jsonb_build_object('cheque_id', v_line, 'status', 'presented', 'created_at', pg_temp.ms(10, 10)));
  perform pg_temp.put('issued_cheque_events', gen_random_uuid()::text, jsonb_build_object('cheque_id', v_line, 'status', 'cleared', 'created_at', pg_temp.ms(8, 10)));

  v_line := gen_random_uuid()::text;
  perform pg_temp.put('supplier_entries', gen_random_uuid()::text, jsonb_build_object('supplier_id', v_spice, 'kind', 'paidOut', 'amount_cents', -1800000, 'note', 'CHEQUE BOC 000440', 'created_at', pg_temp.ms(25, 15)));
  perform pg_temp.put('issued_cheques', v_line, jsonb_build_object('supplier_id', v_spice, 'customer_name', 'SPICE GARDEN WHOLESALE', 'number', '000440', 'bank', 'BOC', 'cheque_date', pg_temp.ms(20), 'amount_cents', 1800000, 'status', 'issued', 'created_at', pg_temp.ms(25, 15), 'updated_at', pg_temp.ms(25, 15)));
  perform pg_temp.put('issued_cheque_events', gen_random_uuid()::text, jsonb_build_object('cheque_id', v_line, 'status', 'issued', 'created_at', pg_temp.ms(25, 15)));
  perform pg_temp.put('issued_cheque_events', gen_random_uuid()::text, jsonb_build_object('cheque_id', v_line, 'status', 'presented', 'created_at', pg_temp.ms(20, 10)));
  perform pg_temp.put('issued_cheque_events', gen_random_uuid()::text, jsonb_build_object('cheque_id', v_line, 'status', 'bounced', 'created_at', pg_temp.ms(19, 10)));
  perform pg_temp.put('supplier_entries', gen_random_uuid()::text, jsonb_build_object('supplier_id', v_spice, 'kind', 'bouncedCheque', 'amount_cents', 1800000, 'note', 'BOC 000440', 'created_at', pg_temp.ms(19, 10)));
end $$;

do $$
declare
  v_day int;
  v_sale int;
  v_count int;
  v_lines int;
  v_pick text;
  v_item record;
  v_qty bigint;
  v_unit int;
  v_customer text;
  v_method text;
  v_hour int;
  v_roll float;
  v_payload jsonb;
  v_sellable text[] := array['cable', 'charger', 'cover', 'tee_s', 'tee_m', 'tee_l', 'tee_xl', 'chilli', 'turmeric', 'pepper', 'rice', 'saree', 'wire', 'pipe', 'paper'];
  v_traders text[] := array['rizwan', 'perera', 'kumar', 'silva'];
  v_now_hour int := extract(hour from now() at time zone 'Asia/Colombo')::int;
  v_a15_sale text;
  v_return_from text;
  v_void_sale text;
  v_exchange_from text;
  v_exchange_return text;
  v_exchange_cents bigint;
begin
  perform setseed(0.2026);
  for v_day in reverse 30..0 loop
    v_count := 2 + floor(random() * 4)::int;
    for v_sale in 1..v_count loop
      v_customer := null;
      v_roll := random();
      if v_roll < 0.3 then
        v_customer := v_traders[1 + floor(random() * 4)::int];
      elsif v_roll < 0.38 then
        v_customer := 'fathima';
      end if;
      v_lines := 1 + floor(random() * 3)::int;
      v_payload := '[]'::jsonb;
      for i in 1..v_lines loop
        v_pick := v_sellable[1 + floor(random() * array_length(v_sellable, 1))::int];
        select * into v_item from demo_items where k = v_pick;
        v_unit := 0;
        v_qty := case when v_item.is_decimal then (1 + floor(random() * 8)::int) * 500 else (1 + floor(random() * 3)::int) * 1000 end;
        if v_customer is not null and v_customer <> 'fathima' and jsonb_array_length(v_item.units) > 1 and random() < 0.5 then
          v_unit := 1;
          v_qty := (1 + floor(random() * 2)::int) * 1000;
        end if;
        v_payload := v_payload || jsonb_build_array(jsonb_build_object('k', v_pick, 'u', v_unit, 'q', v_qty));
      end loop;
      v_method := case
        when v_customer is not null then (case when random() < 0.6 then 'credit' else 'cash' end)
        else (array['cash', 'cash', 'cash', 'cash', 'card', 'lankaQr', 'bankTransfer'])[1 + floor(random() * 7)::int]
      end;
      v_hour := case when v_day = 0 then greatest(0, v_now_hour - v_sale) else 8 + v_sale * 2 end;
      perform pg_temp.sell(v_day, v_hour, floor(random() * 50)::int, v_customer, v_method, (array['OWNER', 'KAMAL', 'KAMAL', 'NUWAN'])[1 + floor(random() * 4)::int], v_payload, case when random() < 0.1 then 5 else 0 end, case when v_method = 'bankTransfer' then 'TXN' || (100000 + floor(random() * 900000)::int)::text else '' end);
    end loop;
    if v_day = 26 then
      v_return_from := pg_temp.sell(26, 19, 10, null, 'cash', 'KAMAL', '[{"k":"nokia","q":1000,"serials":["356789104455120"]},{"k":"charger","q":1000}]'::jsonb);
    end if;
    if v_day = 20 then
      perform pg_temp.sell(20, 19, 20, 'kumar', 'credit', 'OWNER', '[{"k":"redmi","q":2000,"serials":["864512039871234","864512039871235"]},{"k":"nokia","q":3000,"serials":["356789104455121","356789104455122","356789104455123"]}]'::jsonb);
    end if;
    if v_day = 14 then
      v_a15_sale := pg_temp.sell(14, 19, 30, null, 'card', 'NUWAN', '[{"k":"a15","q":1000,"serials":["352099115678901"]},{"k":"cover","q":1000}]'::jsonb);
    end if;
    if v_day = 6 then
      perform pg_temp.sell(6, 19, 40, null, 'lankaQr', 'OWNER', '[{"k":"a15","q":1000,"serials":["352099115678902"]},{"k":"panadol","q":2000},{"k":"soap","q":3000}]'::jsonb);
    end if;
    if v_day = 2 then
      perform pg_temp.sell(2, 19, 50, 'fathima', 'cash', 'KAMAL', '[{"k":"soap","u":1,"q":1000},{"k":"panadol","u":1,"q":2000}]'::jsonb, 5);
    end if;
    if v_day = 24 then
      perform pg_temp.give_back(v_return_from, 24, 11, '[{"k":"nokia","q":1000,"serials":["356789104455120"]}]'::jsonb);
    end if;
    if v_day = 9 then
      perform pg_temp.give_back(v_a15_sale, 9, 12, '[{"k":"cover","q":1000}]'::jsonb);
    end if;
    if v_day = 18 then
      v_void_sale := pg_temp.sell(18, 19, 55, 'perera', 'credit', 'KAMAL', '[{"k":"saree","q":20000},{"k":"tee_l","u":1,"q":1000}]'::jsonb);
      perform pg_temp.give_back(v_void_sale, 18, 20, '[{"k":"saree","q":20000},{"k":"tee_l","u":1,"q":1000}]'::jsonb, 'credit', '', 'VOID');
      perform pg_temp.put('activity_log', gen_random_uuid()::text, jsonb_build_object('staff_name', 'NUWAN', 'action', 'VOID', 'detail', pg_temp.number_of(v_void_sale) || ' VOIDED, WRONG CUSTOMER', 'created_at', pg_temp.ms(18, 20)));
    end if;
    if v_day = 11 then
      v_exchange_from := pg_temp.sell(11, 19, 45, null, 'cash', 'KAMAL', '[{"k":"tee_m","q":2000}]'::jsonb);
    end if;
    if v_day = 7 then
      perform pg_temp.sell(7, 19, 50, 'kumar', 'cheque', 'OWNER', '[{"k":"a15","q":2000,"serials":["352099115678903","352099115678904"]}]'::jsonb, 0, '', '[{"m":"cheque","bank":"SAMPATH","no":"778899","days":-10}]'::jsonb);
    end if;
    if v_day = 4 then
      v_exchange_return := pg_temp.give_back(v_exchange_from, 4, 11, '[{"k":"tee_m","q":1000}]'::jsonb, 'cash', 'EXCHANGE', 'SIZE TOO SMALL');
      select (r.payload ->> 'total_cents')::bigint into v_exchange_cents from public.records r join demo_shop s on r.shop_id = s.id where r.table_name = 'sales' and r.id = v_exchange_return;
      perform pg_temp.sell(4, 11, 5, null, 'cash', 'KAMAL', '[{"k":"tee_l","q":1000},{"k":"tee_xl","q":1000}]'::jsonb, 0, '', jsonb_build_array(jsonb_build_object('m', 'cash', 'a', v_exchange_cents, 'ref', 'EXCHANGE ' || pg_temp.number_of(v_exchange_return)), jsonb_build_object('m', 'cash')));
      perform pg_temp.put('activity_log', gen_random_uuid()::text, jsonb_build_object('staff_name', 'KAMAL', 'action', 'EXCHANGE', 'detail', pg_temp.number_of(v_exchange_return) || ' EXCHANGED FOR NEW ITEMS', 'created_at', pg_temp.ms(4, 11, 5)));
    end if;
    if v_day = 3 then
      perform pg_temp.sell(3, 19, 45, 'rizwan', 'credit', 'OWNER', '[{"k":"rice","u":1,"q":4000},{"k":"chilli","u":1,"q":1000}]'::jsonb, 0, '', null, 'DELIVERY: KANDY LORRY NB-4521, 5 PACKAGES');
    end if;
    if v_day = 1 then
      perform pg_temp.sell(1, 19, 55, null, 'card', 'NUWAN', '[{"k":"charger","q":2000},{"k":"cable","q":3000},{"k":"paper","q":2000}]'::jsonb, 0, '', '[{"m":"card","a":500000},{"m":"lankaQr","a":300000,"ref":"QR 88213"},{"m":"cash"}]'::jsonb);
    end if;
  end loop;
end $$;

do $$
declare
  v_cover text := (select id from demo_items where k = 'cover');
  v_consign text := (select id from demo_suppliers where k = 'consign');
begin
  perform pg_temp.put('consignments', gen_random_uuid()::text, jsonb_build_object('item_id', v_cover, 'supplier_id', v_consign, 'qty_milli', -5000, 'unit_cost_cents', 55000, 'created_at', pg_temp.ms(1, 10)));
  perform pg_temp.move('cover', -5000, 'supplierReturn', 'shop', pg_temp.ms(1, 10));
  perform pg_temp.put('activity_log', gen_random_uuid()::text, jsonb_build_object('staff_name', 'OWNER', 'action', 'CONSIGNMENT RETURNED', 'detail', 'BACK COVER GALAXY A15: 5 PCS TO CITY ACCESSORIES', 'created_at', pg_temp.ms(1, 10)));
end $$;

do $$
declare
  v_customer record;
  v_balance bigint;
  v_payment bigint;
  v_cheque text;
begin
  for v_customer in select * from demo_customers where k in ('perera', 'kumar', 'fathima') loop
    select coalesce(sum((r.payload ->> 'amount_cents')::bigint), 0) into v_balance from public.records r join demo_shop s on r.shop_id = s.id where r.table_name = 'customer_entries' and r.device_id = 'demo-seed' and r.payload ->> 'customer_id' = v_customer.id;
    v_payment := (v_balance * 4 / 10) / 100000 * 100000;
    if v_payment <= 0 then continue; end if;
    perform pg_temp.put('payments', gen_random_uuid()::text, jsonb_build_object('sale_id', null, 'customer_id', v_customer.id, 'method', 'cash', 'amount_cents', v_payment, 'reference', '', 'created_at', pg_temp.ms(4, 15)));
    perform pg_temp.put('customer_entries', gen_random_uuid()::text, jsonb_build_object('customer_id', v_customer.id, 'kind', 'payment', 'amount_cents', -v_payment, 'note', 'CASH', 'sale_id', null, 'cheque_id', null, 'created_at', pg_temp.ms(4, 15)));
  end loop;

  select * into v_customer from demo_customers where k = 'rizwan';
  v_cheque := gen_random_uuid()::text;
  perform pg_temp.put('cheques', v_cheque, jsonb_build_object('customer_id', v_customer.id, 'customer_name', v_customer.name, 'number', '123456', 'bank', 'BOC', 'cheque_date', pg_temp.ms(-5), 'amount_cents', 2500000, 'sale_id', null, 'created_at', pg_temp.ms(3, 14)));
  perform pg_temp.put('cheque_events', gen_random_uuid()::text, jsonb_build_object('cheque_id', v_cheque, 'status', 'holding', 'created_at', pg_temp.ms(3, 14)));
  perform pg_temp.put('payments', gen_random_uuid()::text, jsonb_build_object('sale_id', null, 'customer_id', v_customer.id, 'method', 'cheque', 'amount_cents', 2500000, 'reference', 'BOC 123456', 'created_at', pg_temp.ms(3, 14)));
  perform pg_temp.put('customer_entries', gen_random_uuid()::text, jsonb_build_object('customer_id', v_customer.id, 'kind', 'payment', 'amount_cents', -2500000, 'note', 'CHEQUE BOC 123456', 'sale_id', null, 'cheque_id', v_cheque, 'created_at', pg_temp.ms(3, 14)));

  select * into v_customer from demo_customers where k = 'kumar';
  v_cheque := gen_random_uuid()::text;
  perform pg_temp.put('cheques', v_cheque, jsonb_build_object('customer_id', v_customer.id, 'customer_name', v_customer.name, 'number', '654321', 'bank', 'PEOPLES BANK', 'cheque_date', pg_temp.ms(3), 'amount_cents', 1500000, 'sale_id', null, 'created_at', pg_temp.ms(9, 14)));
  perform pg_temp.put('cheque_events', gen_random_uuid()::text, jsonb_build_object('cheque_id', v_cheque, 'status', 'holding', 'created_at', pg_temp.ms(9, 14)));
  perform pg_temp.put('cheque_events', gen_random_uuid()::text, jsonb_build_object('cheque_id', v_cheque, 'status', 'deposited', 'created_at', pg_temp.ms(3, 10)));
  perform pg_temp.put('payments', gen_random_uuid()::text, jsonb_build_object('sale_id', null, 'customer_id', v_customer.id, 'method', 'cheque', 'amount_cents', 1500000, 'reference', 'PEOPLES BANK 654321', 'created_at', pg_temp.ms(9, 14)));
  perform pg_temp.put('customer_entries', gen_random_uuid()::text, jsonb_build_object('customer_id', v_customer.id, 'kind', 'payment', 'amount_cents', -1500000, 'note', 'CHEQUE PEOPLES BANK 654321', 'sale_id', null, 'cheque_id', v_cheque, 'created_at', pg_temp.ms(9, 14)));

  select * into v_customer from demo_customers where k = 'perera';
  v_cheque := gen_random_uuid()::text;
  perform pg_temp.put('cheques', v_cheque, jsonb_build_object('customer_id', v_customer.id, 'customer_name', v_customer.name, 'number', '111222', 'bank', 'HNB', 'cheque_date', pg_temp.ms(15), 'amount_cents', 500000, 'sale_id', null, 'created_at', pg_temp.ms(22, 14)));
  perform pg_temp.put('cheque_events', gen_random_uuid()::text, jsonb_build_object('cheque_id', v_cheque, 'status', 'holding', 'created_at', pg_temp.ms(22, 14)));
  perform pg_temp.put('cheque_events', gen_random_uuid()::text, jsonb_build_object('cheque_id', v_cheque, 'status', 'deposited', 'created_at', pg_temp.ms(15, 10)));
  perform pg_temp.put('cheque_events', gen_random_uuid()::text, jsonb_build_object('cheque_id', v_cheque, 'status', 'cleared', 'created_at', pg_temp.ms(13, 10)));
  perform pg_temp.put('payments', gen_random_uuid()::text, jsonb_build_object('sale_id', null, 'customer_id', v_customer.id, 'method', 'cheque', 'amount_cents', 500000, 'reference', 'HNB 111222', 'created_at', pg_temp.ms(22, 14)));
  perform pg_temp.put('customer_entries', gen_random_uuid()::text, jsonb_build_object('customer_id', v_customer.id, 'kind', 'payment', 'amount_cents', -500000, 'note', 'CHEQUE HNB 111222', 'sale_id', null, 'cheque_id', v_cheque, 'created_at', pg_temp.ms(22, 14)));

  select * into v_customer from demo_customers where k = 'silva';
  v_cheque := gen_random_uuid()::text;
  perform pg_temp.put('cheques', v_cheque, jsonb_build_object('customer_id', v_customer.id, 'customer_name', v_customer.name, 'number', '333444', 'bank', 'NSB', 'cheque_date', pg_temp.ms(8), 'amount_cents', 3500000, 'sale_id', null, 'created_at', pg_temp.ms(16, 14)));
  perform pg_temp.put('cheque_events', gen_random_uuid()::text, jsonb_build_object('cheque_id', v_cheque, 'status', 'holding', 'created_at', pg_temp.ms(16, 14)));
  perform pg_temp.put('cheque_events', gen_random_uuid()::text, jsonb_build_object('cheque_id', v_cheque, 'status', 'deposited', 'created_at', pg_temp.ms(8, 10)));
  perform pg_temp.put('cheque_events', gen_random_uuid()::text, jsonb_build_object('cheque_id', v_cheque, 'status', 'bounced', 'created_at', pg_temp.ms(5, 10)));
  perform pg_temp.put('payments', gen_random_uuid()::text, jsonb_build_object('sale_id', null, 'customer_id', v_customer.id, 'method', 'cheque', 'amount_cents', 3500000, 'reference', 'NSB 333444', 'created_at', pg_temp.ms(16, 14)));
  perform pg_temp.put('customer_entries', gen_random_uuid()::text, jsonb_build_object('customer_id', v_customer.id, 'kind', 'payment', 'amount_cents', -3500000, 'note', 'CHEQUE NSB 333444', 'sale_id', null, 'cheque_id', v_cheque, 'created_at', pg_temp.ms(16, 14)));
  perform pg_temp.put('customer_entries', gen_random_uuid()::text, jsonb_build_object('customer_id', v_customer.id, 'kind', 'bouncedCheque', 'amount_cents', 3500000, 'note', 'NSB 333444', 'sale_id', null, 'cheque_id', v_cheque, 'created_at', pg_temp.ms(5, 10)));
end $$;

do $$
declare
  v_day int;
  v_categories text[] := array['TEA AND FOOD', 'PORTER', 'TRANSPORT', 'PACKING', 'STATIONERY', 'BROKER COMMISSION', 'RENT AND BILLS', 'SALARY', 'OTHER'];
  v_notes text[] := array['TEA FOR STAFF', 'LORRY UNLOADING', 'THREE WHEEL TO GODOWN', 'POLYTHENE BAGS', 'BILL BOOKS', 'BROKER FOR KANDY ORDER', 'ELECTRICITY BILL', 'KAMAL WEEKLY PAY', 'SHOP CLEANING'];
  v_pick int;
  v_expected bigint;
begin
  perform setseed(0.77);
  for v_day in reverse 14..0 loop
    v_pick := 1 + floor(random() * 9)::int;
    perform pg_temp.put('expenses', gen_random_uuid()::text, jsonb_build_object('category', v_categories[v_pick], 'note', v_notes[v_pick], 'amount_cents', (5 + floor(random() * 60)::int) * 10000, 'created_at', pg_temp.ms(v_day, 13)));
  end loop;
  for v_day in reverse 7..0 loop
    perform pg_temp.put('cash_movements', gen_random_uuid()::text, jsonb_build_object('kind', 'openingFloat', 'amount_cents', 500000, 'note', 'FLOAT', 'staff_name', 'OWNER', 'created_at', pg_temp.ms(v_day, 8)));
  end loop;
  perform pg_temp.put('cash_movements', gen_random_uuid()::text, jsonb_build_object('kind', 'cashIn', 'amount_cents', 2000000, 'note', 'CHANGE FROM BANK', 'staff_name', 'OWNER', 'created_at', pg_temp.ms(3, 9)));
  perform pg_temp.put('cash_movements', gen_random_uuid()::text, jsonb_build_object('kind', 'cashOut', 'amount_cents', 5000000, 'note', 'BANK DEPOSIT', 'staff_name', 'NUWAN', 'created_at', pg_temp.ms(1, 17)));
  for v_day in reverse 6..1 loop
    v_expected := (150 + floor(random() * 250)::int) * 100000;
    perform pg_temp.put('cash_ups', gen_random_uuid()::text, jsonb_build_object('expected_cents', v_expected, 'counted_cents', v_expected - case when v_day = 3 then 20000 else 0 end, 'note', case when v_day = 3 then 'SHORT RS 200' else '' end, 'created_at', pg_temp.ms(v_day, 21)));
  end loop;
end $$;

select pg_temp.put('staff', gen_random_uuid()::text, jsonb_build_object('name', 'KAMAL', 'role', 'cashier', 'pin_hash', pg_temp.pin_hash('1111', 'ZGVtby1rYW1hbC1zYWx0'), 'is_active', true, 'created_at', pg_temp.ms(60)));
select pg_temp.put('staff', gen_random_uuid()::text, jsonb_build_object('name', 'NUWAN', 'role', 'manager', 'pin_hash', pg_temp.pin_hash('2222', 'ZGVtby1udXdhbi1zYWx0'), 'is_active', true, 'created_at', pg_temp.ms(60)));
select pg_temp.put('staff', gen_random_uuid()::text, jsonb_build_object('name', 'RUWAN', 'role', 'cashier', 'pin_hash', pg_temp.pin_hash('3333', 'ZGVtby1ydXdhbi1zYWx0'), 'is_active', false, 'created_at', pg_temp.ms(90)));

select pg_temp.put('activity_log', gen_random_uuid()::text, jsonb_build_object('staff_name', a.staff, 'action', a.action, 'detail', a.detail, 'created_at', pg_temp.ms(a.days_ago, a.hh)))
from (values
  ('OWNER', 'PRICES CHANGED', '4 ITEMS BY 5%', 20, 9),
  ('KAMAL', 'REMOVED LINE', 'FAST CHARGER 25W  1 PCS  2,950.00', 12, 15),
  ('NUWAN', 'BARGAINED PRICE', 'SAMSUNG GALAXY A15 128GB: 54,990.00 TO 53,500.00 PER PCS', 14, 19),
  ('KAMAL', 'DISCOUNT', 'BZ-Z-0042: 250.00 OFF 5,000.00', 8, 16),
  ('OWNER', 'STOCK COUNTED', 'USB C CABLE 1M: -5', 7, 18)
) as a(staff, action, detail, days_ago, hh);

do $$
declare
  v_job record;
  v_sale text;
  v_number text;
  v_at bigint;
  v_balance bigint;
begin
  for v_job in select * from (values
    ('JOB-Z-0001', 'SAMAN KUMARA', '0778889990', 'SAMSUNG A12', 'SCREEN BROKEN', 1400000, 500000, 'collected', 12, 10),
    ('JOB-Z-0002', 'AYESHA RIZVI', '0767778889', 'IPHONE 11', 'BATTERY DRAINS FAST', 1800000, 1000000, 'ready', 6, 4),
    ('JOB-Z-0003', 'DINESH RAJ', '0756667778', 'REDMI NOTE 10', 'CHARGING PORT LOOSE', 450000, 0, 'repairing', 3, 2),
    ('JOB-Z-0004', 'MOHAMED NAZEER', '0745556667', 'NOKIA 105', 'NO DISPLAY', 250000, 100000, 'received', 0, 0)
  ) as r(number, customer, phone, device, fault, charge, advance, status, days_ago, updated_days_ago) loop
    perform pg_temp.put('repairs', gen_random_uuid()::text, jsonb_build_object('number', v_job.number, 'customer_name', v_job.customer, 'phone', v_job.phone, 'description', v_job.device, 'note', v_job.fault, 'amount_cents', v_job.charge, 'advance_cents', v_job.advance, 'status', v_job.status, 'created_at', pg_temp.ms(v_job.days_ago, 11), 'updated_at', pg_temp.ms(v_job.updated_days_ago, 15)));
    perform pg_temp.put('activity_log', gen_random_uuid()::text, jsonb_build_object('staff_name', 'OWNER', 'action', 'REPAIR JOB CREATED', 'detail', v_job.number || ' ' || v_job.device, 'created_at', pg_temp.ms(v_job.days_ago, 11)));
    if v_job.advance > 0 then
      perform pg_temp.put('payments', gen_random_uuid()::text, jsonb_build_object('sale_id', null, 'customer_id', null, 'method', 'cash', 'amount_cents', v_job.advance, 'reference', 'ADVANCE ' || v_job.number, 'created_at', pg_temp.ms(v_job.days_ago, 11)));
    end if;
    if v_job.status = 'collected' then
      v_sale := gen_random_uuid()::text;
      v_number := pg_temp.next_number();
      v_at := pg_temp.ms(v_job.updated_days_ago, 15);
      v_balance := v_job.charge - v_job.advance;
      perform pg_temp.put('sale_lines', gen_random_uuid()::text, jsonb_build_object('sale_id', v_sale, 'line_no', 0, 'item_id', null, 'description', 'REPAIR ' || v_job.number || ' ' || v_job.device, 'unit_name', 'NOS', 'factor', 1, 'qty_milli', 1000, 'unit_price_cents', v_balance, 'amount_cents', v_balance, 'note', '', 'cost_cents', 0));
      perform pg_temp.put('sales', v_sale, jsonb_build_object('number', v_number, 'tier', 'retail', 'subtotal_cents', v_balance, 'discount_cents', 0, 'total_cents', v_balance, 'tendered_cents', 1000000, 'change_cents', 1000000 - v_balance, 'created_at', v_at, 'customer_id', null, 'customer_name', '', 'kind', 'sale', 'original_sale_id', null, 'note', '', 'staff_name', 'OWNER', 'vat_cents', (v_balance * 18 + 59) / 118));
      perform pg_temp.put('payments', gen_random_uuid()::text, jsonb_build_object('sale_id', v_sale, 'customer_id', null, 'method', 'cash', 'amount_cents', v_balance, 'reference', '', 'created_at', v_at));
      perform pg_temp.put('activity_log', gen_random_uuid()::text, jsonb_build_object('staff_name', 'OWNER', 'action', 'REPAIR COLLECTED', 'detail', v_job.number || ' FINAL ' || to_char(v_job.charge / 100.0, 'FM999,999,990.00') || ', BALANCE ON ' || v_number, 'created_at', v_at));
    end if;
  end loop;
end $$;

select pg_temp.put('held_bills', gen_random_uuid()::text, jsonb_build_object('label', 'LADY IN BLUE SAREE', 'payload', jsonb_build_object('customer', null, 'lines', jsonb_build_array(pg_temp.cart_line('saree', 6000), pg_temp.cart_line('tee_m', 2000)), 'tier', 'retail'), 'created_at', pg_temp.ms(0, 9)));

do $$
declare
  v_customer record;
  v_lines jsonb;
begin
  select * into v_customer from demo_customers where k = 'silva';
  v_lines := jsonb_build_array(pg_temp.cart_line('wire', 200000), pg_temp.cart_line('pipe', 40000));
  perform pg_temp.put('quotes', gen_random_uuid()::text, jsonb_build_object('number', 'Q-Z-0001', 'label', 'SILVA HARDWARE NEW BUILDING', 'payload', jsonb_build_object('customer', jsonb_build_object('isArchived', false, 'creditLimitCents', v_customer.credit_limit, 'address', v_customer.address, 'id', v_customer.id, 'name', v_customer.name, 'phone', v_customer.phone, 'tier', v_customer.tier), 'lines', v_lines, 'tier', 'retail'), 'customer_id', v_customer.id, 'total_cents', 200 * 42000 + 40 * 85000, 'status', 'open', 'expires_at', pg_temp.ms(-12), 'created_at', pg_temp.ms(2, 12), 'updated_at', pg_temp.ms(2, 12)));
  v_lines := jsonb_build_array(pg_temp.cart_line('a15', 3000));
  perform pg_temp.put('quotes', gen_random_uuid()::text, jsonb_build_object('number', 'Q-Z-0002', 'label', 'OFFICE PHONES 3 UNITS', 'payload', jsonb_build_object('customer', null, 'lines', v_lines, 'tier', 'retail'), 'customer_id', null, 'total_cents', 3 * 5499000, 'status', 'open', 'expires_at', pg_temp.ms(5), 'created_at', pg_temp.ms(19, 12), 'updated_at', pg_temp.ms(19, 12)));
  v_lines := jsonb_build_array(pg_temp.cart_line('paper', 10000));
  perform pg_temp.put('quotes', gen_random_uuid()::text, jsonb_build_object('number', 'Q-Z-0003', 'label', 'SCHOOL PAPER ORDER', 'payload', jsonb_build_object('customer', null, 'lines', v_lines, 'tier', 'retail'), 'customer_id', null, 'total_cents', 10 * 210000, 'status', 'converted', 'expires_at', pg_temp.ms(-4), 'created_at', pg_temp.ms(10, 12), 'updated_at', pg_temp.ms(8, 12)));
end $$;

select r.table_name, count(*) as rows_added
from public.records r join demo_shop s on r.shop_id = s.id
where r.device_id = 'demo-seed'
group by r.table_name
order by r.table_name;
