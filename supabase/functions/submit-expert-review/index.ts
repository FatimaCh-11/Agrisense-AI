import { createClient } from "npm:@supabase/supabase-js@2.49.1";
import { z } from "npm:zod@3.23.8";
import { corsHeaders, jsonResponse, requiredSecret } from "../_shared/http.ts";

const reviewSchema = z.object({
  diagnosis_id: z.string().uuid(),
  verdict: z.enum(["confirmed", "corrected"]),
  corrected_disease_id: z.string().uuid().nullable().optional(),
  notes: z.string().trim().min(1).max(2000),
}).strict().superRefine((value, ctx) => {
  if (value.verdict === "corrected" && !value.corrected_disease_id) {
    ctx.addIssue({ code: z.ZodIssueCode.custom, path: ["corrected_disease_id"], message: "Choose the corrected disease." });
  }
  if (value.verdict === "confirmed" && value.corrected_disease_id) {
    ctx.addIssue({ code: z.ZodIssueCode.custom, path: ["corrected_disease_id"], message: "A confirmed diagnosis cannot include a correction." });
  }
});

Deno.serve(async (request) => {
  if (request.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (request.method !== "POST") return jsonResponse({ error: "Method not allowed" }, 405);
  try {
    const jwt = (request.headers.get("Authorization") ?? "").replace(/^Bearer\s+/i, "");
    if (!jwt) return jsonResponse({ error: "Sign in to continue." }, 401);
    const url = requiredSecret("SUPABASE_URL");
    const anonKey = requiredSecret("SUPABASE_ANON_KEY");
    const serviceKey = requiredSecret("SUPABASE_SERVICE_ROLE_KEY");
    const caller = createClient(url, anonKey, { auth: { persistSession: false, autoRefreshToken: false } });
    const { data: auth, error: authError } = await caller.auth.getUser(jwt);
    if (authError || !auth.user) return jsonResponse({ error: "Your session has expired. Sign in again." }, 401);
    const body = reviewSchema.safeParse(await request.json().catch(() => null));
    if (!body.success) return jsonResponse({ error: "Add a note and choose a valid review result." }, 400);

    const service = createClient(url, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });
    const { data: profile } = await service.from("profiles").select("role").eq("id", auth.user.id).single();
    if (profile?.role !== "expert") return jsonResponse({ error: "Only expert accounts can review diagnoses." }, 403);
    const { data: allowed, error: rateError } = await service.rpc("consume_rate_limit", {
      p_user_id: auth.user.id, p_endpoint: "expert-review", p_limit: 20, p_window_seconds: 3600,
    });
    if (rateError) throw rateError;
    if (!allowed) return jsonResponse({ error: "You have reached the review limit for this hour." }, 429);

    const { data: status, error } = await service.rpc("submit_expert_review", {
      p_expert_id: auth.user.id,
      p_diagnosis_id: body.data.diagnosis_id,
      p_verdict: body.data.verdict,
      p_corrected_disease_id: body.data.corrected_disease_id ?? null,
      p_notes: body.data.notes,
    });
    if (error) {
      const message = error.message.toLowerCase();
      if (message.includes("no longer awaiting") || message.includes("already been reviewed")) {
        return jsonResponse({ error: "Another expert has already reviewed this case." }, 409);
      }
      if (message.includes("not found") || message.includes("not assigned")) {
        return jsonResponse({ error: "This case is no longer available in your review queue." }, 404);
      }
      if (message.includes("knowledge-base disease")) {
        return jsonResponse({ error: "Choose a knowledge-base disease for this crop." }, 400);
      }
      throw error;
    }
    await service.from("audit_logs").insert({
      actor_id: auth.user.id,
      action: "diagnosis.expert_review_submitted",
      entity: "diagnoses",
      entity_id: body.data.diagnosis_id,
      metadata: { verdict: body.data.verdict, status },
    });
    return jsonResponse({ diagnosis_id: body.data.diagnosis_id, status });
  } catch (error) {
    console.error("submit-expert-review failed", error);
    return jsonResponse({ error: "Could not submit this review. Please retry." }, 503);
  }
});
