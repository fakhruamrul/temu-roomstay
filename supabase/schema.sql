-- TEMU ROOMSTAY database schema (bookings + Admin-only room blocking).
-- This reference schema mirrors the production Supabase project.
create schema if not exists extensions;
create extension if not exists btree_gist with schema extensions;
alter extension btree_gist set schema extensions;
set search_path = public, extensions;

create table if not exists public.admin_users (
  user_id uuid primary key references auth.users(id) on delete cascade,
  created_at timestamptz not null default now()
);

create table if not exists public.bookings (
  id uuid primary key default gen_random_uuid(),
  guest_id text not null,
  guest_name text not null,
  check_in date not null,
  check_out date not null,
  room_type text not null check (room_type in ('King Bedroom','Super Single Bedroom')),
  room_number text not null,
  notes text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint bookings_valid_dates check (check_out > check_in),
  constraint bookings_no_overlap exclude using gist (
    room_number with =,
    daterange(check_in, check_out, '[)') with &&
  )
);

create table if not exists public.room_closures (
  id uuid primary key default gen_random_uuid(),
  room_number text not null check (room_number in (
    'BILIK 1','BILIK 2','BILIK 3','BILIK 4',
    'BILIK 5','BILIK 6','BILIK 7','BILIK 8'
  )),
  start_date date not null,
  end_date date not null,
  reason text not null check (reason in (
    'Maintenance',
    'Kelengkapan tidak mencukupi',
    'Pembersihan / Deep Cleaning',
    'Kerosakan bilik',
    'Kegunaan dalaman',
    'Lain-lain'
  )),
  notes text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint room_closures_valid_dates check (end_date >= start_date),
  constraint room_closures_no_overlap exclude using gist (
    room_number with =,
    daterange(start_date, end_date, '[]') with &&
  )
);

create index if not exists bookings_guest_id_idx on public.bookings (guest_id);
create index if not exists bookings_check_in_idx on public.bookings (check_in);
create index if not exists room_closures_dates_idx on public.room_closures (start_date, end_date);

alter table public.admin_users enable row level security;
alter table public.bookings enable row level security;
alter table public.room_closures enable row level security;

drop policy if exists "Admin can read own allowlist row" on public.admin_users;
create policy "Admin can read own allowlist row"
on public.admin_users for select to authenticated
using ((select auth.uid()) = user_id);

drop policy if exists "Admins can manage bookings" on public.bookings;
create policy "Admins can manage bookings"
on public.bookings for all to authenticated
using (exists (select 1 from public.admin_users au where au.user_id = (select auth.uid())))
with check (exists (select 1 from public.admin_users au where au.user_id = (select auth.uid())));

drop policy if exists "Admins can manage room closures" on public.room_closures;
create policy "Admins can manage room closures"
on public.room_closures for all to authenticated
using (exists (select 1 from public.admin_users au where au.user_id = (select auth.uid())))
with check (exists (select 1 from public.admin_users au where au.user_id = (select auth.uid())));

grant select on public.admin_users to authenticated;
grant select, insert, update, delete on public.bookings to authenticated;
grant select, insert, update, delete on public.room_closures to authenticated;
revoke all on public.admin_users from anon;
revoke all on public.bookings from anon;
revoke all on public.room_closures from anon;

create or replace function public.set_booking_updated_at()
returns trigger language plpgsql set search_path = ''
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;
drop trigger if exists trg_bookings_updated_at on public.bookings;
create trigger trg_bookings_updated_at before update on public.bookings
for each row execute function public.set_booking_updated_at();

create or replace function public.prevent_booking_in_closed_room()
returns trigger language plpgsql set search_path = ''
as $$
begin
  if TG_OP = 'UPDATE' then
    if old.room_number <= new.room_number then
      perform pg_advisory_xact_lock(hashtextextended(old.room_number, 0));
      if old.room_number <> new.room_number then
        perform pg_advisory_xact_lock(hashtextextended(new.room_number, 0));
      end if;
    else
      perform pg_advisory_xact_lock(hashtextextended(new.room_number, 0));
      perform pg_advisory_xact_lock(hashtextextended(old.room_number, 0));
    end if;
  else
    perform pg_advisory_xact_lock(hashtextextended(new.room_number, 0));
  end if;
  if exists (
    select 1 from public.room_closures c
    where c.room_number = new.room_number
      and daterange(c.start_date, c.end_date, '[]')
          && daterange(new.check_in, new.check_out, '[)')
  ) then
    raise exception 'ROOM_CLOSED: Bilik ini ditutup untuk sebahagian atau semua tarikh yang dipilih.'
      using errcode = 'P0001';
  end if;
  return new;
end;
$$;
drop trigger if exists trg_prevent_booking_in_closed_room on public.bookings;
create trigger trg_prevent_booking_in_closed_room
before insert or update of room_number, check_in, check_out
on public.bookings for each row
execute function public.prevent_booking_in_closed_room();

create or replace function public.prevent_closing_booked_room()
returns trigger language plpgsql set search_path = ''
as $$
begin
  if TG_OP = 'UPDATE' then
    if old.room_number <= new.room_number then
      perform pg_advisory_xact_lock(hashtextextended(old.room_number, 0));
      if old.room_number <> new.room_number then
        perform pg_advisory_xact_lock(hashtextextended(new.room_number, 0));
      end if;
    else
      perform pg_advisory_xact_lock(hashtextextended(new.room_number, 0));
      perform pg_advisory_xact_lock(hashtextextended(old.room_number, 0));
    end if;
  else
    perform pg_advisory_xact_lock(hashtextextended(new.room_number, 0));
  end if;
  if exists (
    select 1 from public.bookings b
    where b.room_number = new.room_number
      and daterange(b.check_in, b.check_out, '[)')
          && daterange(new.start_date, new.end_date + 1, '[)')
  ) then
    raise exception 'BOOKING_EXISTS: Tidak boleh tutup bilik kerana terdapat tempahan pada tarikh yang dipilih.'
      using errcode = 'P0001';
  end if;
  return new;
end;
$$;
drop trigger if exists trg_prevent_closing_booked_room on public.room_closures;
create trigger trg_prevent_closing_booked_room
before insert or update of room_number, start_date, end_date
on public.room_closures for each row
execute function public.prevent_closing_booked_room();

create or replace function public.set_room_closure_updated_at()
returns trigger language plpgsql set search_path = ''
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;
drop trigger if exists trg_room_closures_updated_at on public.room_closures;
create trigger trg_room_closures_updated_at before update on public.room_closures
for each row execute function public.set_room_closure_updated_at();

revoke execute on function public.set_booking_updated_at() from public, anon, authenticated;
revoke execute on function public.prevent_booking_in_closed_room() from public, anon, authenticated;
revoke execute on function public.prevent_closing_booked_room() from public, anon, authenticated;
revoke execute on function public.set_room_closure_updated_at() from public, anon, authenticated;
