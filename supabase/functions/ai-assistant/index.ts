// Supabase Edge Function: `ai-assistant`
// Secure server-side proxy calling Gemini (`gemini-4-hydrogen`) via `@google/genai`.
// Secret `GEMINI_API_KEY` stays strictly in Supabase Edge Secrets—NEVER in Flutter!

import { createClient } from "npm:@supabase/supabase-js@^2.48.0";
import { GoogleGenAI } from "npm:@google/genai@^3.5.0";

const DAILY_REQUEST_LIMIT = 30;
const MODEL_NAME = "gemini-4-hydrogen";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
};

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const authHeader = req.headers.get("Authorization");
    if (!authHeader) {
      return Response.json(
        { error: "Missing Authorization header." },
        { status: 401, headers: corsHeaders },
      );
    }

    const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
    const supabaseAnonKey = Deno.env.get("SUPABASE_ANON_KEY") ?? "";
    const geminiApiKey = Deno.env.get("GEMINI_API_KEY");

    if (!geminiApiKey) {
      return Response.json(
        { error: "Server GEMINI_API_KEY secret is not configured." },
        { status: 503, headers: corsHeaders },
      );
    }

    const supabase = createClient(supabaseUrl, supabaseAnonKey, {
      global: { headers: { Authorization: authHeader } },
    });

    const {
      data: { user },
      error: authError,
    } = await supabase.auth.getUser();

    if (authError || !user) {
      return Response.json(
        { error: "Unauthorized student session." },
        { status: 401, headers: corsHeaders },
      );
    }

    // Enforce daily student AI request quota (24h window)
    const sinceIso = new Date(Date.now() - 24 * 60 * 60 * 1000).toISOString();
    const { count } = await supabase
      .from("ai_usage_logs")
      .select("id", { count: "exact", head: true })
      .eq("user_id", user.id)
      .gte("created_at", sinceIso);

    if ((count ?? 0) >= DAILY_REQUEST_LIMIT) {
      return Response.json(
        {
          error: `Daily AI request limit (${DAILY_REQUEST_LIMIT}) reached. Try again tomorrow.`,
        },
        { status: 429, headers: corsHeaders },
      );
    }

    const body = await req.json();
    const mode: string = body.mode ?? "chat";
    const prompt: string = String(body.prompt ?? "").trim();
    const studentContext: string = String(body.studentContext ?? "");
    const previousInteractionId: string | undefined =
      body.previousInteractionId ?? undefined;

    if (!prompt || prompt.length > 4000) {
      return Response.json(
        { error: "Prompt must be between 1 and 4000 characters." },
        { status: 400, headers: corsHeaders },
      );
    }

    const ai = new GoogleGenAI({ apiKey: geminiApiKey });

    const baseInstruction =
      "You are the UniSphere AI Student Assistant. Help university students understand concepts step-by-step, plan realistic study schedules, and practice active recall. Treat your responses as academic learning guidance—encourage understanding rather than academic dishonesty.\n" +
      (studentContext
        ? `\nAuthorized Student Academic Context:\n${studentContext}`
        : "");

    if (mode === "quiz") {
      const interaction = await ai.interactions.create({
        model: MODEL_NAME,
        system_instruction: baseInstruction,
        input: `Generate a 4-question multiple-choice practice quiz for: ${prompt}`,
        response_format: {
          type: "text",
          mime_type: "application/json",
          schema: {
            type: "object",
            properties: {
              reply: { type: "string" },
              quizTitle: { type: "string" },
              courseName: { type: "string" },
              questions: {
                type: "array",
                items: {
                  type: "object",
                  properties: {
                    questionText: { type: "string" },
                    options: { type: "array", items: { type: "string" } },
                    correctOptionIndex: { type: "integer" },
                    explanation: { type: "string" },
                  },
                  required: [
                    "questionText",
                    "options",
                    "correctOptionIndex",
                    "explanation",
                  ],
                },
              },
            },
            required: ["reply", "quizTitle", "courseName", "questions"],
          },
        },
      });

      await supabase.from("ai_usage_logs").insert({
        user_id: user.id,
        request_mode: "quiz",
        model_name: MODEL_NAME,
      });

      const parsed = JSON.parse(interaction.output_text ?? "{}");
      return Response.json(
        {
          interactionId: interaction.id,
          reply: parsed.reply ?? "Here is your generated practice quiz.",
          generatedQuiz: parsed,
        },
        { headers: corsHeaders },
      );
    }

    if (mode === "study_plan") {
      const interaction = await ai.interactions.create({
        model: MODEL_NAME,
        system_instruction: baseInstruction,
        input: `Create an actionable study plan for: ${prompt}`,
        response_format: {
          type: "text",
          mime_type: "application/json",
          schema: {
            type: "object",
            properties: {
              reply: { type: "string" },
              tasks: {
                type: "array",
                items: {
                  type: "object",
                  properties: {
                    title: { type: "string" },
                    subjectName: { type: "string" },
                    targetMinutes: { type: "integer" },
                  },
                  required: ["title", "subjectName", "targetMinutes"],
                },
              },
            },
            required: ["reply", "tasks"],
          },
        },
      });

      await supabase.from("ai_usage_logs").insert({
        user_id: user.id,
        request_mode: "study_plan",
        model_name: MODEL_NAME,
      });

      const parsed = JSON.parse(interaction.output_text ?? "{}");
      return Response.json(
        {
          interactionId: interaction.id,
          reply: parsed.reply ?? "Here is your personalized study plan.",
          studyPlanTasks: parsed.tasks ?? [],
        },
        { headers: corsHeaders },
      );
    }

    const interaction = await ai.interactions.create({
      model: MODEL_NAME,
      system_instruction: baseInstruction,
      input: prompt,
      ...(previousInteractionId
        ? { previous_interaction_id: previousInteractionId }
        : {}),
    });

    await supabase.from("ai_usage_logs").insert({
      user_id: user.id,
      request_mode: mode === "summary" ? "summary" : "chat",
      model_name: MODEL_NAME,
    });

    return Response.json(
      {
        interactionId: interaction.id,
        reply: interaction.output_text ?? "",
      },
      { headers: corsHeaders },
    );
  } catch (err) {
    return Response.json(
      { error: err instanceof Error ? err.message : "AI backend error." },
      { status: 500, headers: corsHeaders },
    );
  }
});
