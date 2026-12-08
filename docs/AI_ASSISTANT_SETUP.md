# AI Student Assistant Backend Setup (Phase 7)

UniSphere **never** embeds `GEMINI_API_KEY`, OpenRouter, or other LLM secrets inside the Flutter client. All generative AI calls pass through a secured Supabase Edge Function (`ai-assistant`) with JWT verification and daily usage limits.

---

## 1. Apply the Phase 7 SQL Migration
Run [20261130000006_phase7_ai_assistant.sql](../supabase/migrations/20261130000006_phase7_ai_assistant.sql) in the Supabase SQL Editor to create `public.ai_usage_logs` and its RLS policies.

## 2. Store Your Gemini API Key as a Server Secret
```bash
supabase secrets set GEMINI_API_KEY="YOUR_SECRET_GEMINI_KEY"
```

## 3. Deploy the Edge Function
```bash
supabase functions deploy ai-assistant
```

Once deployed, authenticated UniSphere mobile clients automatically invoke `ai-assistant` using their user session JWT—no extra client keys required!
