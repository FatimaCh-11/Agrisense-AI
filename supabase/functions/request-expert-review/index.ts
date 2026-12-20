import { createClient } from "npm:@supabase/supabase-js@2.49.1";
import { z } from "npm:zod@3.23.8";
import { corsHeaders, jsonResponse, requiredSecret } from "../_shared/http.ts";

const bodySchema = z.object({ diagnosis_id: z.string().uuid() }).strict();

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
    if (authError || !auth.user) return jsonResponse({ error: "Your session has expired. Please sign in again." }, 401);
    const userClient = createClient(url, anonKey, {
      auth: { persistSession: false, autoRefreshToken: false },
      global: { headers: { Authorization: `Bearer ${jwt}` } },
    });
    const body = bodySchema.safeParse(await request.json().catch(() => null));
    if (!body.success) return jsonResponse({ error: "Choose a valid diagnosis." }, 400);
    const service = createClient(url, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });
    const { data: profile, error: profileError } = await userClient.from("profiles")
      .select("role").eq("id", auth.user.id).maybeSingle();
    if (profileError) {
      console.error("request-expert-review profile lookup failed", { userId: auth.user.id, code: profileError.code });
      return jsonResponse({ error: "We could not verify your account role. Please retry." }, 500);
    }
    if (!profile) return jsonResponse({ error: "Your account profile is missing. Please contact support." }, 403);
    if (String(profile.role ?? "").trim().toLowerCase() !== "farmer") {
      return jsonResponse({ error: "Only farmers can request this review." }, 403);
    }
    const { data: allowed, error: limitError } = await service.rpc("consume_rate_limit", {
      p_user_id: auth.user.id, p_endpoint: "request-expert-review", p_limit: 5, p_window_seconds: 3600,
    });
    if (limitError) return jsonResponse({ error: "Review requests are temporarily unavailable. Please retry." }, 503);
    if (!allowed) return jsonResponse({ error: "You have reached the hourly expert review request limit. Try again later." }, 429);
    const { data: diagnosis, error } = await service.from("diagnoses")
      .select("id,farmer_id,status").eq("id", body.data.diagnosis_id).single();
    if (error || !diagnosis) return jsonResponse({ error: "That diagnosis could not be found." }, 404);
    if (diagnosis.farmer_id !== auth.user.id) return jsonResponse({ error: "You can request review only for your own diagnosis." }, 403);
    if (diagnosis.status !== "pending_review") {
      const { error: updateError } = await service.from("diagnoses").update({ status: "pending_review" }).eq("id", diagnosis.id);
      if (updateError) {
        console.error("request-expert-review status update failed", { diagnosisId: diagnosis.id, code: updateError.code, message: updateError.message });
        return jsonResponse({ error: "The review request could not be saved. Please retry." }, 500);
      }
    }
    await service.from("audit_logs").insert({
      actor_id: auth.user.id, action: "diagnosis.expert_review_requested", entity: "diagnoses",
      entity_id: diagnosis.id, metadata: { request_source: "farmer_result_screen" },
    });
    return jsonResponse({ diagnosis_id: diagnosis.id, status: "pending_review" });
  } catch (error) {
    console.error("request-expert-review failed", error);
    return jsonResponse({ error: "Could not request expert review. Please try again." }, 503);
  }
});
