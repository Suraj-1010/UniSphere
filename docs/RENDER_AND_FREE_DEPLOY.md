# Deploying UniSphere Publicly on Render (100% Free Tier)

This guide connects **UniSphere** to:
1. **Supabase PostgreSQL Database & Authentication** (Free Tier)
2. **Free AI API Key** (**Google AI Studio Gemini**, **OpenRouter Free**, or **Groq Free**)
3. **Render.com Public Web Hosting & Secured AI Proxy** (Free Tier)

> **Security Rule:** Never paste `GEMINI_API_KEY`, `OPENROUTER_API_KEY`, `GROQ_API_KEY`, or Supabase `service_role` keys into GitHub or Flutter source files. All secrets stay encrypted inside **Render Environment Variables**, and Flutter automatically reads only public config from `/api/public-config` while routing AI requests securely through `/api/ai-assistant`.

---

## Step 1: Connect Free Supabase PostgreSQL Database (2 minutes)

1. Go to [https://supabase.com](https://supabase.com) and click **New Project** (Free tier).
2. In your new project, open **SQL Editor -> New Query**.
3. Open [supabase/full_setup.sql](../supabase/full_setup.sql), copy its entire contents, paste it into the SQL Editor, and click **Run**.
   - This creates all tables (`profiles`, `universities`, `courses`, `schedules`, `assignments`, `attendance`, `notes`, `study_sessions`, `flashcards`, `quizzes`, `quiz_questions`, `quiz_attempts`, `expenses`, `budgets`, `student_directory`, `skills`, `skill_requests`, `marketplace_listings`, `marketplace_favorites`, `conversations`, `messages`, `community_posts`, `comments`, `user_blocks`, `content_reports`, `ai_usage_logs`, `notifications`), Row Level Security policies, storage buckets (`avatars`, `marketplace`), and seed universities in one step.
   - **Already running UniSphere 1.0?** Run only [20261231000009_social_2_0.sql](../supabase/migrations/20261231000009_social_2_0.sql) instead, and do it **before** you deploy 2.0. It keeps your data and is safe to run twice.
4. Go to **Project Settings -> API** and copy:
   - **Project URL** (`SUPABASE_URL`, e.g. `https://xxxx.supabase.co`)
   - **Publishable / anon public key** (`SUPABASE_ANON_KEY`)
5. *(Recommended for web login redirects)* Go to **Authentication -> URL Configuration** and add your Render URL (e.g. `https://unisphere.onrender.com/**`) to **Redirect URLs**.

---

## Step 2: Get a Free AI API Key (1 minute)

Pick **any ONE** free AI provider (you only need to set one key in Render):

| Provider | Free Key URL | Render Env Variable | Default Free Model (`AI_MODEL`) |
| :--- | :--- | :--- | :--- |
| **Google Gemini (Recommended)** | [aistudio.google.com/apikey](https://aistudio.google.com/apikey) | `GEMINI_API_KEY` | `gemini-2.5-flash` |
| **OpenRouter Free** | [openrouter.ai/keys](https://openrouter.ai/keys) | `OPENROUTER_API_KEY` | `openrouter/free` |
| **Groq Free** | [console.groq.com/keys](https://console.groq.com/keys) | `GROQ_API_KEY` | `llama-3.3-70b-versatile` |

---

## Step 3: Deploy Publicly on Render.com (One-Click Blueprint)

1. Go to [https://dashboard.render.com](https://dashboard.render.com) and sign in with GitHub.
2. Click **New + -> Blueprint**.
3. Select your repository: **`https://github.com/Suraj-1010/UniSphere`**.
4. Render automatically detects [render.yaml](../render.yaml) and [Dockerfile](../Dockerfile) and prompts for your environment variables:
   - `SUPABASE_URL` → Paste your Supabase Project URL
   - `SUPABASE_ANON_KEY` → Paste your Supabase anon public key
   - `GEMINI_API_KEY` → Paste your free Google AI Studio key *(or leave blank and fill `OPENROUTER_API_KEY` or `GROQ_API_KEY` instead, updating `AI_MODEL` if using OpenRouter/Groq)*
5. Click **Apply** and wait for the Docker build to finish.
6. Verify deployment health at `https://<your-service>.onrender.com/api/health` — it will report:
   ```json
   {
     "status": "ok",
     "service": "unisphere-render",
     "supabaseConfigured": true,
     "aiConfigured": true,
     "aiProvider": "gemini"
   }
   ```

Everyone can now open **`https://<your-service>.onrender.com`** on desktop or mobile to sign up, use the database, chat as Students/Teachers, and converse with UniSphere AI!

---

## Bonus: Connecting the Android Phone APK to Your Live Render + Supabase Backend

Once your Render site is live, build an Android APK wired to the exact same cloud database and Render AI backend:

```bash
flutter build apk --release \
  --dart-define=APP_ENV=production \
  --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=YOUR_PUBLIC_ANON_KEY \
  --dart-define=AI_API_BASE_URL=https://YOUR_SERVICE.onrender.com/api/ai-assistant \
  --dart-define=PUBLIC_APP_URL=https://YOUR_SERVICE.onrender.com
```
