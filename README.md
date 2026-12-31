# UniSphere

> **Everything a student needs, in one place.**

UniSphere is a complete, production-oriented cross-platform mobile student ecosystem built with **Flutter**, **Material 3**, **Riverpod**, **GoRouter**, and **Supabase (PostgreSQL + Edge Functions)**.

---

## New in 2.0

- **New look** with bundled fonts, light and dark themes, and layouts for phones (bottom bar), tablets (side rail) and desktops (full sidebar, side-by-side chat).
- **Community feed**: photos, polls, five reactions, reposts and quotes, hashtags and trending topics, Hot / New / Top sorting, a Following feed, threaded comments with votes, and best answers.
- **Chat**: replies, reactions, photos, edit and delete, "Seen", unread counts and a two-pane inbox on wide screens.
- **Share** posts, listings, events and spaces to a chat, your feed, or any other app.
- **Stories, Bites, Spaces and Events**: 24-hour stories, swipeable study cards you can save as flashcards, group channels, and campus events with Going / Interested.
- **GPA calculator, study streaks and badges.**

> **Upgrading an existing Supabase project?** Run [`20261231000009_social_2_0.sql`](supabase/migrations/20261231000009_social_2_0.sql) **before** you deploy 2.0. The new app needs its tables, and it also stops signed-in users from editing other people's posts.

The design and reasoning are in the [2.0 plan](docs/superpowers/plans/2026-12-31-unisphere-2.0.md).

---

## Application Modules

1. **Authentication & Student Profiles** — Email/Password, Google & Apple OAuth, Email Verification, Password Recovery, Avatar Upload (`avatars` bucket), University/Course/Department onboarding, and GDPR/Store-compliant Account Deletion (`delete_own_account()`).
2. **Personalized Student Dashboard** — Live dynamic greeting, profile summary, today's classes, upcoming deadlines & exams, weighted attendance standing, daily study goal bar, monthly wallet snapshot, unread notification badge, offline sync indicator, and quick-access hub.
3. **Academic Management** — Course directory & course detail hub, conflict-validated weekly timetable, deadline-sorted assignments & exams, and weighted attendance tracker (`<75%` alert threshold).
4. **Study Hub** — Study planner, multi-preset Pomodoro timer with session logging, 7-day rolling study analytics, subject-linked digital notes, and custom flashcard decks with 3D flip-card study sessions.
5. **Student Wallet & Expense Tracker** — Private multi-currency (`USD`, `EUR`, `GBP`, `INR`, `JPY`, `CAD`, `AUD`, `KRW`) expense CRUD, category budgets with `80%` / `100%` alerts, Daily/Weekly/Monthly reports, and custom-painted interactive Category Donut & 7-Day Trend charts.
6. **Student Skill Exchange** — Teach/Learn skill profiles, deterministic `SkillMatcher` reciprocal swap ranking, learning requests, session scheduling, peer ratings, and direct messaging.
7. **Student Marketplace** — 8 student product categories, multi-photo uploads (`marketplace` bucket), search & price/category filters, saved favorites, Mark Sold toggle, buyer-seller chat, and reporting/blocking.
8. **Examination Center** — Course-based custom & AI-generated quizzes, timed examination runner with auto-submit, score calculation, progress charts, explanations, and wrong-answer review.
9. **Student Community** — Categorized student discussions, Q&A, comments, likes, bookmarks, search, `SpamProtectionGuard` rate/link filtering, content reporting, and user blocking.
10. **AI Student Assistant** — Backend-proxied conversational AI (`supabase/functions/ai-assistant` powered by `@google/genai` with zero client-side API keys), context-aware academic summaries, 1-tap Study Planner task import, 1-tap AI Quiz generation, daily usage quotas, and academic integrity notices.

---

## Architecture

UniSphere uses a clean **feature-first architecture** with strict separation between UI (`presentation`), business contracts (`domain`), and dual cloud/offline persistence (`data`):

```text
lib/
  main.dart
  app/
    app.dart
    frame/            # bottom bar, rail and sidebar
    router.dart
    theme/
  core/
    constants/
    errors/
    services/
    utils/
    widgets/
  features/
    authentication/
    dashboard/
    academic/
    study/
    wallet/
    marketplace/
    skill_exchange/
    examination/
    community/        # feed, posts, chat
    social/           # stories, bites, spaces, events, people, search
    share/
    student_tools/    # GPA, streaks
    ai_assistant/
    notifications/
    profile/
  shared/
    models/
    widgets/
```

---

## Running & Building UniSphere

### 1. Environment Variables (Optional for Offline/Local Mode, Required for Cloud Sync)
Copy `.env.example.json` to `.env.json` (git-ignored) when connecting your Supabase project:

```bash
cp .env.example.json .env.json
```

> **Security Rule:** Never place Gemini, OpenRouter, or `service_role` keys inside `.env.json` or Flutter client code. Only public `SUPABASE_URL`, `SUPABASE_ANON_KEY`, and HTTPS backend proxy URLs belong in client configuration.

See:
- [docs/RENDER_AND_FREE_DEPLOY.md](docs/RENDER_AND_FREE_DEPLOY.md) — **One-Click Free Public Deployment on Render + Free AI API (Gemini / OpenRouter / Groq) + Supabase PostgreSQL (`supabase/full_setup.sql`)**
- [docs/SUPABASE_PHASE2_SETUP.md](docs/SUPABASE_PHASE2_SETUP.md) — Auth, OAuth deep links & Storage setup
- [docs/AI_ASSISTANT_SETUP.md](docs/AI_ASSISTANT_SETUP.md) — Secured `ai-assistant` Edge Function setup
- [docs/RELEASE_AND_DEPLOYMENT.md](docs/RELEASE_AND_DEPLOYMENT.md) — Full 7-migration order, Security Audit, Android APK/AAB signing & iOS Xcode archiving

### 2. Run on Android
```bash
flutter run -d android
# Or with cloud Supabase config:
flutter run -d android --dart-define-from-file=.env.json
```

### 3. Run on iOS (Requires macOS with Xcode & CocoaPods)
```bash
cd ios && pod install && cd ..
open -a Simulator
flutter run -d ios --dart-define-from-file=.env.json
```

### 4. Quality Gates & Release Builds
```bash
flutter analyze
flutter test
flutter build apk --release
```

Database rules have their own checks. They need a local PostgreSQL you can create databases on:
```bash
bash supabase/tests/run.sh
```

---

## Development Roadmap Checklist

- [x] **Phase 1: Foundation** — Flutter project, feature-first folder architecture, Material 3 Light/Dark theme system, GoRouter 5-tab navigation shell, reusable UI components, local preference persistence, and initial Student Dashboard.
- [x] **Phase 2: Authentication** — Supabase setup (`supabase_flutter`), PostgreSQL migrations & RLS (`universities`, `profiles`, `avatars` storage bucket, `delete_own_account` RPC), registration, email/Google/Apple sign-in, email verification, password recovery, student profile creation/edit with photo upload, session routing, and account deletion.
- [x] **Phase 3: Academic Management** — PostgreSQL migrations & RLS (`courses`, `schedules`, `assignments`, `attendance`), local/cloud dual persistence, Course Directory & Course Detail screen, Weekly Class Timetable, Assignment & Exam Deadline Manager, Attendance Tracker & statistics, and live Dashboard synchronization.
- [x] **Phase 4: Study Hub & Examination Center** — PostgreSQL migrations & RLS (`notes`, `study_sessions`, `flashcards`, `quizzes`, `quiz_questions`, `quiz_attempts`), Pomodoro timer & session tracking, Study Planner & Exam Countdowns, subject-linked Digital Notes (wired to Course Detail), Custom Flashcard Decks & flip-card trainer, Custom Quiz Builder, Timed Examination Runner, Score Progress Charts, Explanations, Wrong-Answer Review, and live Dashboard study-goal sync.
- [x] **Phase 5: Student Wallet** — PostgreSQL migrations & strict owner RLS (`expenses`, `budgets`), private multi-currency expense CRUD, Daily/Weekly/Monthly spending reports, interactive Category Donut & 7-Day Trend charts, configurable monthly budget alerts, and live Dashboard wallet synchronization.
- [x] **Phase 6: Social Features** — PostgreSQL migrations & RLS (`student_directory`, `skills`, `skill_requests`, `marketplace_listings`, `marketplace_favorites`, `conversations`, `messages`, `community_posts`, `comments`, `user_blocks`, `content_reports`), Reciprocal Skill Exchange matching & session rating, 8-category Student Marketplace with multi-photo uploads & favorites, Direct Messaging inbox & threads, Student Community discussions, spam protection, content reporting, and user blocking.
- [x] **Phase 7: AI Integration** — PostgreSQL quota table (`ai_usage_logs`), secured Supabase Edge Function (`supabase/functions/ai-assistant`), context-aware academic summaries, 1-tap Study Planner import, 1-tap AI Quiz generation, rate/quota controls, and academic integrity notices.
- [x] **Phase 8: Notifications & Offline Support** — PostgreSQL `notifications` table & RLS, OS permission & local alert service (`flutter_local_notifications`), smart class/assignment/exam reminder scanner, category notification preferences, offline cache across notes/schedules/sessions/expenses, and Last-Write-Wins timestamp conflict synchronization (`connectivity_plus`).
- [x] **Phase 9: Testing, Security Review & Release Builds** — Comprehensive unit & widget test suite across all 10 modules, HTTPS transport & cleartext-traffic hardening, Android keystore signing support & branded splash vector, release runbooks, and verified `app-release.apk` build.
- [x] **UniSphere 2.0** — Redesign, responsive layouts, rebuilt community and chat, sharing, stories, bites, spaces, events, GPA and streaks.
