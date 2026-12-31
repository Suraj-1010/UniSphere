# UniSphere — Security Audit, Release & Deployment Guide (Phase 9)

This guide covers the Phase 9 security verification audit, Supabase PostgreSQL + Edge Function deployment order, and production release packaging for **Android (APK / Play Store AAB)** and **iOS (App Store IPA via Xcode)**.

---

## 1. Security & Privacy Verification Audit

| Security Domain | Verification Status | Implementation Details |
| :--- | :--- | :--- |
| **Zero Client-Side Secret Keys** | Verified | `lib/` and `.env.example.json` contain zero Gemini, OpenRouter, or Supabase `service_role` keys. AI requests execute exclusively via `supabase/functions/ai-assistant/index.ts` where `GEMINI_API_KEY` resides in encrypted Supabase Edge secrets. |
| **Encrypted Transport (HTTPS)** | Verified | `EnvironmentConfig.isSecureEndpointUrl` rejects cleartext `http://` production URLs, and `android:usesCleartextTraffic="false"` is enforced in `android/app/src/main/AndroidManifest.xml`. |
| **Row Level Security (RLS)** | Verified | Enabled on every user-data table across all SQL migrations (`profiles`, `courses`, `schedules`, `assignments`, `attendance`, `notes`, `study_sessions`, `flashcards`, `quizzes`, `quiz_questions`, `quiz_attempts`, `expenses`, `budgets`, `student_directory`, `skills`, `skill_requests`, `marketplace_listings`, `marketplace_favorites`, `conversations`, `messages`, `community_posts`, `comments`, `user_blocks`, `content_reports`, `ai_usage_logs`, `notifications`). |
| **Financial & Personal Privacy** | Verified | `expenses` and `budgets` use strict owner-only RLS (`auth.uid() = user_id`). Public peer discovery uses `student_directory` (synced by database trigger without exposing student email addresses). |
| **Moderation & Anti-Spam** | Verified | `SpamProtectionGuard` blocks rapid message/post floods and link spam; `user_blocks` and `content_reports` let students block abusive peers and report posts, comments, listings, or profiles across Community, Marketplace, and Skill Exchange. |
| **Marketplace Payment Safety** | Verified | No raw card collection or unverified payment gateway exists; transactions coordinate campus pickup via direct messaging with explicit safety notices. |
| **Account Deletion Compliance** | Verified | `AccountSettingsScreen` invokes `public.delete_own_account()` (`SECURITY DEFINER` RPC cascading `auth.users` deletion across all student tables), satisfying Apple App Store & Google Play data-deletion policies. |

---

## 2. Supabase Backend Deployment Order

Run the SQL migrations in exact chronological order in your Supabase project (via `supabase db push` or the Supabase SQL Editor):

1. `supabase/migrations/20261130000001_phase2_auth_and_profiles.sql`
2. `supabase/migrations/20261130000002_phase3_academic_management.sql`
3. `supabase/migrations/20261130000003_phase4_study_and_exams.sql`
4. `supabase/migrations/20261130000004_phase5_student_wallet.sql`
5. `supabase/migrations/20261130000005_phase6_social_features.sql`
6. `supabase/migrations/20261130000006_phase7_ai_assistant.sql`
7. `supabase/migrations/20261130000007_phase8_notifications_and_sync.sql`
8. `supabase/migrations/20261210000008_phase10_student_teacher_chat.sql`
9. `supabase/migrations/20261231000009_social_2_0.sql` (run it before deploying the 2.0 app)
10. Optional university directory seed: `supabase/seed.sql`

### Deploy the Secured AI Assistant Edge Function

```bash
supabase secrets set GEMINI_API_KEY=your_server_side_gemini_api_key
supabase functions deploy ai-assistant
```

---

## 3. Android Production Build (APK & Google Play App Bundle)

### Optional Upload Keystore Setup (For Google Play Console)
1. Generate an upload keystore:
   ```bash
   keytool -genkey -v -keystore android/upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias unisphere-upload
   ```
2. Copy `android/key.properties.example` to `android/key.properties` (git-ignored) and fill in your credentials.
   *(Note: When `android/key.properties` is absent, `android/app/build.gradle.kts` automatically falls back to local signing so you can build and install `app-release.apk` directly on Android phones during testing.)*

### Build Commands
```bash
# Installable Release APK for direct Android phone installation:
flutter build apk --release --dart-define-from-file=.env.json

# Google Play Store App Bundle (.aab):
flutter build appbundle --release --dart-define-from-file=.env.json
```

Artifacts are written to:
- APK: `build/app/outputs/flutter-apk/app-release.apk`
- Play Store Bundle: `build/app/outputs/bundle/release/app-release.aab`

---

## 4. iOS Production Build (Requires macOS + Xcode)

> **Platform Note:** Apple codesigning and IPA compilation require a macOS machine with Xcode and CocoaPods installed. All iOS configuration files (`ios/Runner/Info.plist` deep links `io.supabase.unisphere`, camera/photo library usage descriptions, iPad + iPhone orientations, and `LaunchScreen.storyboard`) are pre-configured in this repository.

On macOS:
```bash
flutter pub get
cd ios && pod install && cd ..
open ios/Runner.xcworkspace
```
1. In Xcode, select **Runner -> Signing & Capabilities**, choose your Apple Developer Team, and enable **Sign in with Apple** if offering Apple OAuth.
2. Build the App Store distribution archive:
   ```bash
   flutter build ipa --release --dart-define-from-file=.env.json
   ```
3. Upload `build/ios/ipa/*.ipa` via **Xcode Organizer** or **Apple Transporter** to TestFlight / App Store Connect.
