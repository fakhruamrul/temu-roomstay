-- TEMU ROOMSTAY schema. This schema was applied to project egdvvconrocqneeyehwm.
create extension if not exists btree_gist;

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
create index if not exists bookings_guest_id_idx on public.bookings (guest_id);
create index if not exists bookings_check_in_idx on public.bookings (check_in);
alter table public.admin_users enable row level security;
alter table public.bookings enable row level security;

drop policy if exists "Admin can read own allowlist row" on public.admin_users;
create policy "Admin can read own allowlist row"
on public.admin_users for select to authenticated
using ((select auth.uid()) = user_id);

drop policy if exists "Admins can manage bookings" on public.bookings;
create policy "Admins can manage bookings"
on public.bookings for all to authenticated
using (exists (select 1 from public.admin_users au where au.user_id = (select auth.uid())))
with check (exists (select 1 from public.admin_users au where au.user_id = (select auth.uid())));

grant select on public.admin_users to authenticated;
grant select, insert, update, delete on public.bookings to authenticated;
revoke all on public.admin_users from anon;
revoke all on public.bookings from anon;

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
