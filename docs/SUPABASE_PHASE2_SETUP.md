# Supabase Phase 2 Setup Guide (Authentication & Student Profiles)

Follow these steps to connect your own Supabase PostgreSQL backend to UniSphere safely.

---

## 1. Create a Supabase Project
1. Sign in at https://supabase.com/dashboard and create a new project named **UniSphere**.
2. Open **Project Settings -> API** and copy:
   - **Project URL** (`https://<project-ref>.supabase.co`)
   - **Project API Key (`anon` `public`)** — *never* copy the `service_role` secret key into `.env.json`.

---

## 2. Apply Database Schema, Triggers, Storage & RLS
1. Open **SQL Editor** in the Supabase Dashboard.
2. Paste and run [20261130000001_phase2_auth_and_profiles.sql](../supabase/migrations/20261130000001_phase2_auth_and_profiles.sql).
   - This guide covers sign-in only. For every feature, run [full_setup.sql](../supabase/full_setup.sql) instead, or all files in `supabase/migrations` in order.
3. *(Optional)* Paste and run [seed.sql](../supabase/seed.sql) to populate starter international universities (students can also type any custom university name).

---

## 3. Configure Authentication Redirects & Providers
1. Open **Authentication -> URL Configuration** in Supabase:
   - Add Redirect URL: `io.supabase.unisphere://login-callback`
2. **Email Verification & Password Recovery:**
   - Under **Authentication -> Providers -> Email**, keep **Confirm email** enabled for production security.
3. **Google Sign-In (Optional OAuth):**
   - Under **Authentication -> Providers -> Google**, enable Google and supply your Google Cloud OAuth Web Client ID and Secret.
4. **Apple Sign-In (Optional OAuth for iOS/macOS/Web):**
   - Under **Authentication -> Providers -> Apple**, enable Apple and configure your Apple Services ID and key.

---

## 4. Supply Credentials Locally to Flutter
Create `.env.json` in the project root (already excluded by `.gitignore`):

```json
{
  "APP_ENV": "development",
  "SUPABASE_URL": "https://YOUR_PROJECT_REF.supabase.co",
  "SUPABASE_ANON_KEY": "YOUR_PUBLIC_ANON_KEY",
  "AI_API_BASE_URL": ""
}
```

Launch UniSphere with `--dart-define-from-file`:

```bash
flutter run -d android --dart-define-from-file=.env.json
```
