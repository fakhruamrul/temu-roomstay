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

## Multiple rooms for one guest
In the booking form, use **+ Tambah Bilik** to add as many room selections as needed for the same guest and dates. Each room is saved as its own row in `bookings`, so the existing per-room overlap constraint continues to prevent double bookings. When editing, edit each room row separately. Guest History deduplicates same-day check-ins so multiple rooms for one guest count as one stay.

## Room blocking (tutup bilik)
In the **Jadual Bilik** tab, use **Pengurusan Tutup Bilik** to choose one room, a start date, an end date (both dates inclusive), a reason, and optional notes. The available reasons are Maintenance, Kelengkapan tidak mencukupi, Pembersihan / Deep Cleaning, Kerosakan bilik, Kegunaan dalaman, and Lain-lain. Save the closure to show **TUTUP** in that room's daily schedule. Admins can edit or **Buka Semula** (remove) a closure. The database rejects bookings that overlap a closure and rejects closures that overlap an existing booking. Room closures are Admin-only and protected by RLS.

## Database
The database schema is in `supabase/schema.sql`. It creates `bookings`, `room_closures`, and the Admin allow-list `admin_users`; enables RLS; prevents overlapping bookings and overlapping closures for the same room; and blocks booking/closure date conflicts with database triggers.

## Existing V2 records
The old standalone V2 app stores records in that browser's localStorage. This new website cannot read the old file's localStorage automatically. To export the old records:
1. Open the old V2 HTML app in the same browser profile that contains the bookings.
2. Open Developer Tools (F12) → Console.
3. Run: `copy(JSON.stringify(JSON.parse(localStorage.getItem('temuV5Bookings') || '[]'), null, 2))`
4. Save the copied JSON as a file named `temu-roomstay-old-bookings.json`.
5. Sign in to the new website and use **Import Rekod V2**.
6. Check the records and totals carefully. Import skips invalid or overlapping records. Export a backup from the new app regularly.

## Notes
- No public registration screen exists.
- The publishable key is intentionally present in the browser app; security comes from Auth + RLS, not hiding this key.
- Admin allow-list membership is required even after a successful email/password sign-in.
