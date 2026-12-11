# TEMU ROOMSTAY Booking System

Static web app for Vercel + Supabase. The UI uses the existing V2 booking workflow with an online Postgres database and Admin-only authentication.

## Connected project
- Supabase project: `temu-roomstay`
- Project URL: `https://egdvvconrocqneeyehwm.supabase.co`
- Public client key: publishable key (safe for browser use when RLS is enabled).
- Never put a Supabase secret key or service_role key in this repository.

## Deploy to Vercel
1. In Vercel, open the existing `temu-roomstay` project and confirm it is connected to `fakhruamrul/temu-roomstay`.
2. Framework preset: **Other** (static site). Root directory: `.`.
3. No build command is required. Output directory can be left blank or set to `.`.
4. Deploy. Every commit to `main` should trigger a new deployment.

## Create the one Admin account
1. Open Supabase Dashboard → Authentication → Users → Add user.
2. Create the Admin using the email and a strong password you control. Do not enable public sign-ups.
3. Copy that user's UUID from the Users list.
4. Open Supabase SQL Editor and run this statement, replacing the placeholder with the UUID:
   ```sql
   insert into public.admin_users (user_id)
   values ('PASTE-ADMIN-USER-UUID-HERE')
   on conflict (user_id) do nothing;
   ```
5. Open the deployed website and log in with that Admin email/password.

## Database
The database schema is in `supabase/schema.sql`. It creates `bookings` and the Admin allow-list `admin_users`, enables RLS, restricts booking access to allow-listed Admin users and prevents overlapping bookings for the same room using a Postgres exclusion constraint.

## Existing V2 records
The old standalone V2 app stores records in that browser's localStorage. This new website cannot read the old file's localStorage automatically. Export a JSON backup from the old V2 app (or prepare a JSON array with its records), then use **Import Rekod V2** after signing in. Export a backup from this app regularly.

## Notes
- No public registration screen exists.
- The publishable key is intentionally present in the browser app; security comes from Auth + RLS, not hiding this key.
- Admin allow-list membership is required even after a successful email/password sign-in.
