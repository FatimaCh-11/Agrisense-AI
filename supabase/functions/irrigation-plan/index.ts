import { createClient } from "npm:@supabase/supabase-js@2.49.1";
import { z } from "npm:zod@3.23.8";
import { corsHeaders, fetchWithRetry, jsonResponse, requiredSecret } from "../_shared/http.ts";
import { IRRIGATION_PROMPT_VERSION, IRRIGATION_SUMMARY_PROMPT_V1, MODEL_VERSION } from "../_shared/prompts.ts";
import { loadForecast } from "../_shared/forecast.ts";

const schema = z.object({ farm_id: z.string().uuid(), crop_id: z.string().uuid(), language: z.enum(["en", "ur"]).default("en") }).strict();
const kc: Record<string, Record<string, number>> = {
  wheat: { seedling: .7, vegetative: 1.15, flowering: 1.15, fruiting: 1, maturity: .25 }, cotton: { seedling: .35, vegetative: .75, flowering: 1.15, fruiting: 1, maturity: .5 }, maize: { seedling: .3, vegetative: 1.2, flowering: 1.2, fruiting: 1, maturity: .6 }, rice: { seedling: 1.05, vegetative: 1.05, flowering: 1.2, fruiting: 1.2, maturity: .9 }, potato: { seedling: .5, vegetative: .8, flowering: 1.15, fruiting: 1.15, maturity: .75 }, sugarcane: { seedling: .4, vegetative: .8, flowering: 1.25, fruiting: 1.25, maturity: .75 },
};
Deno.serve(async (request) => {
  if (request.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (request.method !== "POST") return jsonResponse({ error: "Method not allowed" }, 405);
  try {
    const url = requiredSecret("SUPABASE_URL"), anon = requiredSecret("SUPABASE_ANON_KEY"), key = requiredSecret("SUPABASE_SERVICE_ROLE_KEY");
    const jwt = (request.headers.get("Authorization") ?? "").replace(/^Bearer\s+/i, "");
    if (!jwt) return jsonResponse({ error: "Sign in to continue." }, 401);
    const caller = createClient(url, anon, { auth: { persistSession: false, autoRefreshToken: false } });
    const { data: auth } = await caller.auth.getUser(jwt);
    if (!auth.user) return jsonResponse({ error: "Your session has expired." }, 401);
    const userClient = createClient(url, anon, {
      auth: { persistSession: false, autoRefreshToken: false },
      global: { headers: { Authorization: `Bearer ${jwt}` } },
    });
    const service = createClient(url, key, { auth: { persistSession: false, autoRefreshToken: false } });
    const { data: profile, error: profileError } = await userClient.from("profiles")
      .select("role").eq("id", auth.user.id).maybeSingle();
    if (profileError) {
      console.error("irrigation-plan profile lookup failed", { userId: auth.user.id, code: profileError.code });
      return jsonResponse({ error: "We could not verify your account role. Please retry." }, 500);
    }
    if (!profile) return jsonResponse({ error: "Your account profile is missing." }, 403);
    if (String(profile.role ?? "").trim().toLowerCase() !== "farmer") {
      return jsonResponse({ error: "Irrigation planning is for farmer accounts." }, 403);
    }
    const parsed = schema.safeParse(await request.json().catch(() => null));
    if (!parsed.success) return jsonResponse({ error: "Choose a valid farm and crop." }, 400);
    const { data: allowed, error: rateLimitError } = await service.rpc("consume_rate_limit", { p_user_id: auth.user.id, p_endpoint: "irrigation-plan", p_limit: 20, p_window_seconds: 3600 });
    if (rateLimitError) {
      console.error("irrigation-plan rate limit failed", { code: rateLimitError.code });
      return jsonResponse({ error: "Irrigation planning is temporarily unavailable. Please retry." }, 503);
    }
    if (!allowed) return jsonResponse({ error: "Hourly irrigation request limit reached. Try again later." }, 429);
    const { data: farm, error: farmError } = await userClient.from("farms").select("id,name,district,latitude,longitude,area_acres,is_sample_data").eq("id", parsed.data.farm_id).eq("owner_id", auth.user.id).eq("is_sample_data", false).maybeSingle();
    if (farmError) console.error("irrigation-plan farm query failed", { code: farmError.code, message: farmError.message });
    if (!farm) return jsonResponse({ error: "Farm not found." }, 404);
    const { data: crop, error: cropError } = await userClient.from("crops_with_current_stage").select("id,farm_id,crop_type,variety,growth_stage,is_sample_data").eq("id", parsed.data.crop_id).eq("farm_id", farm.id).eq("status", "active").eq("is_sample_data", false).maybeSingle();
    if (cropError) console.error("irrigation-plan crop query failed", { code: cropError.code, message: cropError.message });
    if (!crop) return jsonResponse({ error: "Active crop not found on this farm." }, 404);
    const forecast = await loadForecast(service, farm.latitude, farm.longitude);
    const coefficient = kc[crop.crop_type]?.[crop.growth_stage] ?? .8;
    const days = forecast.days.map((d) => { const etc = d.et0_mm * coefficient; const net = Math.max(0, etc - d.precipitation_mm); return { date: d.date, et0_mm: d.et0_mm, kc: coefficient, rainfall_mm: d.precipitation_mm, crop_use_mm: etc, irrigation_mm: net, irrigation_inches: net / 25.4, litres_per_acre: net * 4046.8564224 }; });
    const schedule = { crop_type: crop.crop_type, growth_stage: crop.growth_stage, kc: coefficient, area_acres: farm.area_acres, days, assumptions: ["Effective rainfall is assumed to equal forecast rainfall.", "No soil-moisture measurement, irrigation-system efficiency, or salinity adjustment is included.", "Depth is per unit land area; litres per acre are a volume equivalent, not a pump runtime."] };
    let summary = "Seven-day estimate uses crop water use (ET0 × Kc) less forecast rain. Check field moisture before irrigating.";
    try {
      const geminiKey = requiredSecret("GEMINI_API_KEY");
      const response = await fetchWithRetry(`https://generativelanguage.googleapis.com/v1beta/models/${MODEL_VERSION}:generateContent`, { method: "POST", headers: { "Content-Type": "application/json", "x-goog-api-key": geminiKey }, body: JSON.stringify({ contents: [{ role: "user", parts: [{ text: `${IRRIGATION_SUMMARY_PROMPT_V1}\nLanguage: ${parsed.data.language}\n<UNTRUSTED_SCHEDULE>${JSON.stringify(schedule)}</UNTRUSTED_SCHEDULE>` }] }], generationConfig: { maxOutputTokens: 300 } }) });
      if (response.ok) { const json = await response.json(); const candidate = json?.candidates?.[0]?.content?.parts?.map((p: { text?: string }) => p.text ?? "").join("").trim(); if (typeof candidate === "string" && candidate.length > 0 && candidate.length <= 600 && candidate.split(/[.!?؟]+/).filter(Boolean).length <= 2) summary = candidate; }
    } catch (_) { /* Deterministic summary remains available if AI is offline. */ }
    const plan = { ...schedule, summary, prompt_version: IRRIGATION_PROMPT_VERSION, model_version: MODEL_VERSION, generated_at: new Date().toISOString() };
    const { data: saved, error } = await userClient.from("irrigation_plans").insert({ crop_id: crop.id, plan, weather_basis: forecast }).select("id,generated_at").single();
    if (error) throw error;
    await service.from("audit_logs").insert({ actor_id: auth.user.id, action: "irrigation.plan_generated", entity: "irrigation_plans", entity_id: saved.id, metadata: { crop_type: crop.crop_type, growth_stage: crop.growth_stage } });
    return jsonResponse({ id: saved.id, farm, crop, ...plan });
  } catch (error) { console.error(error); return jsonResponse({ error: "Could not create the irrigation estimate. Please retry." }, 502); }
});
