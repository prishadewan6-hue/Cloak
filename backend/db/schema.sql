-- Cloak database schema (PostgreSQL / Supabase)
-- Run in the Supabase SQL editor.

create type user_role as enum ('staff', 'vendor', 'admin');
create type waste_type as enum ('wet', 'dry', 'garden', 'other');
create type disposal_method as enum ('on_site', 'vendor_pickup');
create type pickup_status as enum ('scheduled', 'completed', 'missed');

-- A bulk generator: society, hostel, hotel, mall, campus
create table generators (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  kind text,
  address text,
  created_at timestamptz not null default now()
);

-- One profile per logged-in user (linked to Supabase auth)
create table profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null,
  role user_role not null,
  generator_id uuid references generators(id),
  phone text,
  created_at timestamptz not null default now()
);

-- Composters, recyclers and other collectors
create table vendors (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  phone text,
  service_type text,
  created_at timestamptz not null default now()
);

-- Daily waste entries (the core feature)
create table waste_logs (
  id uuid primary key default gen_random_uuid(),
  generator_id uuid not null references generators(id),
  logged_by uuid not null references profiles(id),
  log_date date not null default current_date,
  type waste_type not null,
  weight_kg numeric(8,2) not null check (weight_kg >= 0),
  disposal disposal_method not null default 'on_site',
  photo_url text,
  notes text,
  created_at timestamptz not null default now()
);

create index waste_logs_generator_date_idx on waste_logs (generator_id, log_date);

-- Vendor pickups
create table pickups (
  id uuid primary key default gen_random_uuid(),
  generator_id uuid not null references generators(id),
  vendor_id uuid not null references vendors(id),
  scheduled_for date not null,
  status pickup_status not null default 'scheduled',
  collected_kg numeric(8,2) check (collected_kg >= 0),
  confirmed_at timestamptz,
  created_at timestamptz not null default now()
);

create index pickups_generator_date_idx on pickups (generator_id, scheduled_for);

-- Feeds the monthly compliance report and the dashboard
create view monthly_waste_summary as
select
  generator_id,
  date_trunc('month', log_date)::date as month,
  type,
  disposal,
  sum(weight_kg) as total_kg,
  count(*) as entries
from waste_logs
group by generator_id, date_trunc('month', log_date), type, disposal;

-- Days with no log (used for missed-log alerts)
create view days_without_log as
select g.id as generator_id, d::date as missing_date
from generators g
cross join generate_series((current_date - 30)::timestamp, (current_date - 1)::timestamp, interval '1 day') d
where not exists (
  select 1 from waste_logs w
  where w.generator_id = g.id and w.log_date = d::date
);

-- Row level security: turn on, then add policies so users only see their own generator
alter table generators enable row level security;
alter table profiles enable row level security;
alter table waste_logs enable row level security;
alter table pickups enable row level security;
alter table vendors enable row level security;

create policy "own profile" on profiles
  for select using (id = auth.uid());

create policy "own generator logs" on waste_logs
  for all using (
    generator_id = (select generator_id from profiles where id = auth.uid())
  );

create policy "own generator pickups" on pickups
  for select using (
    generator_id = (select generator_id from profiles where id = auth.uid())
  );
