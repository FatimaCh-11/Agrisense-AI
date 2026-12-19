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
    const userClient = createClient(url, anonKey, { auth: { persistSession: false, autoRefreshToken: false } });
    const { data: auth, error: authError } = await userClient.auth.getUser(jwt);
    if (authError || !auth.user) return jsonResponse({ error: "Your session has expired. Please sign in again." }, 401);
    const body = bodySchema.safeParse(await request.json().catch(() => null));
    if (!body.success) return jsonResponse({ error: "Choose a valid diagnosis." }, 400);
    const service = createClient(url, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });
    const { data: row, error } = await service.from("diagnoses")
      .select("farmer_id,image_path,status").eq("id", body.data.diagnosis_id).single();
    if (error || !row) return jsonResponse({ error: "That diagnosis could not be found." }, 404);
    const { data: profile } = await service.from("profiles").select("role").eq("id", auth.user.id).single();
    let allowed = row.farmer_id === auth.user.id || profile?.role === "admin";
    if (!allowed && profile?.role === "expert" && row.status === "pending_review") allowed = true;
    if (!allowed && profile?.role === "expert") {
      const { data: assignment } = await service.from("expert_assignments")
        .select("diagnosis_id").eq("diagnosis_id", body.data.diagnosis_id).eq("expert_id", auth.user.id).maybeSingle();
      allowed = assignment != null;
    }
    if (!allowed) return jsonResponse({ error: "You do not have access to this private photo." }, 403);
    const { data: signed, error: signedError } = await service.storage
      .from("leaf-images").createSignedUrl(row.image_path, 300);
    if (signedError || !signed?.signedUrl) return jsonResponse({ error: "The private image is temporarily unavailable." }, 503);
    await service.from("audit_logs").insert({
      actor_id: auth.user.id, action: "diagnosis.image_signed_url", entity: "diagnoses",
      entity_id: body.data.diagnosis_id, metadata: { expiry_seconds: 300 },
    });
    return jsonResponse({ signed_url: signed.signedUrl, expires_in: 300 });
  } catch (error) {
    console.error("diagnosis-image failed", error);
    return jsonResponse({ error: "Could not open this private photo. Please retry." }, 503);
  }
});
