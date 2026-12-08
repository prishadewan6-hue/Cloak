-- Cloak demo data
-- Run AFTER schema.sql. Safe to run more than once: it clears the demo
-- generator's logs and pickups first, then inserts fresh ones relative to today.
--
-- BEFORE RUNNING: create two users in the Supabase dashboard
-- (Authentication > Users > Add user > Create new user, tick "Auto Confirm User"):
--   admin@demo.cloak.app   (choose any password)
--   staff@demo.cloak.app   (choose any password)
-- This script links them to the demo generator. It does not create logins itself.
--
-- Run it in the Supabase SQL editor (it runs with full rights, so row-level
-- security does not block it).

do $$
declare
  v_gen    constant uuid := '11111111-1111-4111-8111-111111111111';
  v_vend_c constant uuid := '22222222-2222-4222-8222-222222222221';
  v_vend_d constant uuid := '22222222-2222-4222-8222-222222222222';
  v_admin  uuid;
  v_staff  uuid;
begin
  select id into v_admin from auth.users where email = 'admin@demo.cloak.app';
  select id into v_staff from auth.users where email = 'staff@demo.cloak.app';

  if v_admin is null or v_staff is null then
    raise exception
      'Create admin@demo.cloak.app and staff@demo.cloak.app in Authentication > Users first, then run this script again.';
  end if;

  -- Generator
  insert into generators (id, name, kind, address)
  values (v_gen, 'Demo Hostel Mess', 'hostel', 'Demo Campus, Delhi')
  on conflict (id) do nothing;

  -- Profiles (one per demo login)
  insert into profiles (id, full_name, role, generator_id, phone)
  values
    (v_admin, 'Demo Admin', 'admin', v_gen, '+91 90000 00001'),
    (v_staff, 'Demo Staff', 'staff', v_gen, '+91 90000 00002')
  on conflict (id) do nothing;

  -- Vendors
  insert into vendors (id, name, phone, service_type)
  values
    (v_vend_c, 'Green Loop Composters', '+91 90000 00011', 'composter'),
    (v_vend_d, 'Delhi Dry Recyclers',   '+91 90000 00012', 'recycler')
  on conflict (id) do nothing;

  -- Start clean so the script can be re-run
  delete from pickups    where generator_id = v_gen;
  delete from waste_logs where generator_id = v_gen;

  -- 30 days of logs. Days 5, 12 and 19 days ago are skipped on purpose,
  -- so the dashboard has missed days to flag.
  -- Weights follow a fixed pattern (no randomness), so every run looks the same.
  insert into waste_logs (generator_id, logged_by, log_date, type, weight_kg, disposal, notes)
  select v_gen, v_staff, current_date - d, 'wet', 40 + mod(d * 7, 25), 'on_site', 'Kitchen wet waste'
  from generate_series(0, 29) as d
  where d not in (5, 12, 19);

  insert into waste_logs (generator_id, logged_by, log_date, type, weight_kg, disposal, notes)
  select v_gen, v_staff, current_date - d, 'dry', 15 + mod(d * 5, 14), 'vendor_pickup', 'Packaging and paper'
  from generate_series(0, 29) as d
  where d not in (5, 12, 19);

  insert into waste_logs (generator_id, logged_by, log_date, type, weight_kg, disposal, notes)
  select v_gen, v_staff, current_date - d, 'garden', 8 + mod(d * 3, 9), 'vendor_pickup', 'Leaves and clippings'
  from generate_series(0, 29) as d
  where mod(d, 4) = 0 and d not in (5, 12, 19);

  -- Dry-waste pickups every 3 days (one missed)
  insert into pickups (generator_id, vendor_id, scheduled_for, status, collected_kg, confirmed_at)
  select
    v_gen, v_vend_d, current_date - d,
    case when d = 15 then 'missed'::pickup_status else 'completed'::pickup_status end,
    case when d = 15 then null else 40 + mod(d * 11, 15) end,
    case when d = 15 then null else (current_date - d)::timestamp + time '11:00' end
  from generate_series(3, 27, 3) as d;

  -- Garden / compost pickups every 7 days
  insert into pickups (generator_id, vendor_id, scheduled_for, status, collected_kg, confirmed_at)
  select
    v_gen, v_vend_c, current_date - d, 'completed', 18 + mod(d * 3, 10),
    (current_date - d)::timestamp + time '10:00'
  from generate_series(7, 28, 7) as d;

  -- Upcoming pickups
  insert into pickups (generator_id, vendor_id, scheduled_for, status)
  values
    (v_gen, v_vend_d, current_date + 1, 'scheduled'),
    (v_gen, v_vend_c, current_date + 3, 'scheduled');
end
$$;

-- Quick checks (run these after the script)
-- select count(*) from waste_logs;                 -- about 80 rows
-- select * from monthly_waste_summary;
-- select * from days_without_log;                  -- should list the 3 skipped days
-- select status, count(*) from pickups group by status;
