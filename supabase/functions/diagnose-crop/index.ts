import { createClient } from "npm:@supabase/supabase-js@2.49.1";
import { z } from "npm:zod@3.23.8";
import { corsHeaders, encodeBase64, fetchWithRetry, jsonResponse, requiredSecret } from "../_shared/http.ts";
import { DIAGNOSIS_MODEL_VERSION, DIAGNOSIS_PROMPT_V2, IMAGE_GATE_PROMPT_V2, PROMPT_VERSION } from "../_shared/prompts.ts";
import { imageMime, visionPayload } from "../_shared/gemini_vision.ts";

type ServiceClient = ReturnType<typeof createClient<any>>;

class GeminiServiceError extends Error {
  constructor(readonly status: number, readonly kind: "timeout" | "upstream" | "network") {
    super(`Gemini ${kind} error (${status})`);
    this.name = "GeminiServiceError";
  }
}

const requestSchema = z.object({
  image_path: z.string().min(3).max(240).regex(/^[0-9a-f-]{36}\/[A-Za-z0-9._-]+$/i),
  progress_id: z.string().uuid(),
  crop_type: z.enum(["unknown", "wheat", "cotton", "maize", "rice", "potato", "sugarcane"]).default("unknown"),
  crop_id: z.string().uuid().nullable().optional(),
}).strict();
const gateSchema = z.object({
  is_plant: z.boolean(),
  leaf_visible: z.boolean(),
  image_quality: z.enum(["good", "fair", "poor"]),
  explanation: z.string().min(2).max(300),
});
const predictionSchema = z.object({
  disease_id: z.string().min(1).max(80),
  disease_name: z.string().min(1).max(120),
  confidence: z.number().min(0).max(1),
  visible_evidence: z.array(z.string().min(1).max(200)).max(8),
});
const diagnosisSchema = z.object({
  predictions: z.array(predictionSchema).max(3),
  severity: z.enum(["low", "moderate", "high"]),
  affected_area_estimate_percent: z.number().min(0).max(100),
  reasoning_summary: z.string().min(1).max(1200),
  limitations: z.array(z.string().min(1).max(400)).max(8),
  needs_expert_review: z.boolean(),
});
type DiseaseRow = {
  id: string; crop_type: string; name_en: string; name_ur: string; symptoms: string;
  organic_treatment: string; chemical_treatment: string; prevention: string; source_reference: string;
  pathogen_scientific_name: string | null; treatment_approved_by: string | null;
  treatment_approved_at: string | null;
  source_name: string | null; source_verified: boolean; spreading_nature: string | null;
  agronomist_review_status: string; is_verified: boolean;
};
const visualCategories: Record<string, [string, string]> = {
  healthy: ["Healthy", "صحت مند"],
  uncertain: ["Uncertain / other", "غیر یقینی"],
  pest_damage: ["Possible pest damage", "ممکنہ کیڑوں کا نقصان"],
  nutrient_deficiency: ["Possible nutrient deficiency", "ممکنہ غذائی کمی"],
  physical_damage: ["Possible physical damage", "ممکنہ جسمانی نقصان"],
};
const gateResponseSchema = {
  type: "OBJECT",
  properties: { is_plant: { type: "BOOLEAN" }, leaf_visible: { type: "BOOLEAN" }, image_quality: { type: "STRING", enum: ["good", "fair", "poor"] }, explanation: { type: "STRING" } },
  required: ["is_plant", "leaf_visible", "image_quality", "explanation"],
};
const diagnosisResponseSchema = {
  type: "OBJECT",
  properties: {
    predictions: { type: "ARRAY", maxItems: 3, items: { type: "OBJECT", properties: {
      disease_id: { type: "STRING" }, disease_name: { type: "STRING" }, confidence: { type: "NUMBER" },
      visible_evidence: { type: "ARRAY", maxItems: 8, items: { type: "STRING" } },
    }, required: ["disease_id", "disease_name", "confidence", "visible_evidence"] } },
    severity: { type: "STRING", enum: ["low", "moderate", "high"] },
    affected_area_estimate_percent: { type: "NUMBER" }, reasoning_summary: { type: "STRING" },
    limitations: { type: "ARRAY", maxItems: 8, items: { type: "STRING" } }, needs_expert_review: { type: "BOOLEAN" },
  },
  required: ["predictions", "severity", "affected_area_estimate_percent", "reasoning_summary", "limitations", "needs_expert_review"],
};

async function askGemini(apiKey: string, prompt: string, schema: Record<string, unknown>, image: { mimeType: string; data: string }, text: string) {
  const endpoint = "https://generativelanguage.googleapis.com/v1beta/models/" + DIAGNOSIS_MODEL_VERSION + ":generateContent";
  let response: Response;
  try {
    response = await fetchWithRetry(endpoint, {
      method: "POST",
      headers: { "Content-Type": "application/json", "x-goog-api-key": apiKey },
      body: JSON.stringify(visionPayload(prompt, schema, image, text)),
    }, 55_000, 1);
  } catch (error) {
    if (error instanceof DOMException && error.name === "AbortError") {
      throw new GeminiServiceError(504, "timeout");
    }
    throw new GeminiServiceError(502, "network");
  }
  if (!response.ok) {
    console.warn("Gemini image request failed", { status: response.status });
    throw new GeminiServiceError(response.status, "upstream");
  }
  const result = await response.json();
  const textResult = result?.candidates?.[0]?.content?.parts?.map((part: { text?: string }) => part.text ?? "").join("");
  if (typeof textResult !== "string" || !textResult) throw new Error("AI returned an empty response");
  return JSON.parse(textResult);
}

function diseaseText(row: DiseaseRow | null, language: string, type: "name" | "organic" | "chemical" | "prevention"): string {
  if (!row) return "";
  if (type === "name") return language === "ur" && row.name_ur.trim() ? row.name_ur : row.name_en;
  if (type === "organic") return row.organic_treatment;
  if (type === "chemical") return row.chemical_treatment;
  return row.prevention;
}

async function weatherSnapshot(service: ServiceClient, latitude: number, longitude: number): Promise<Record<string, unknown>> {
  const key = latitude.toFixed(2) + "," + longitude.toFixed(2);
  const cached = await service.from("weather_cache").select("data,fetched_at").eq("lat_lng_key", key).maybeSingle();
  if (cached.data && typeof cached.data.fetched_at === "string" &&
      cached.data.data && typeof cached.data.data === "object" && !Array.isArray(cached.data.data) &&
      Date.now() - new Date(cached.data.fetched_at).getTime() < 3 * 60 * 60 * 1000) {
    return cached.data.data as Record<string, unknown>;
  }
  const params = new URLSearchParams({
    latitude: String(latitude), longitude: String(longitude),
    current: "temperature_2m,relative_humidity_2m,precipitation,wind_speed_10m",
    hourly: "precipitation", forecast_days: "2", timezone: "Asia/Karachi",
  });
  const response = await fetchWithRetry("https://api.open-meteo.com/v1/forecast?" + params, { method: "GET" });
  if (!response.ok) throw new Error("Weather service unavailable");
  const raw = await response.json();
  const now = Date.now();
  const times: string[] = raw.hourly?.time ?? [];
  const rain: number[] = raw.hourly?.precipitation ?? [];
  const next36Hours = times.map((time, index) => ({ time: new Date(time).getTime(), rain: rain[index] ?? 0 }))
    .filter((item) => item.time >= now && item.time <= now + 36 * 60 * 60 * 1000);
  const snapshot = {
    temperature_c: raw.current?.temperature_2m ?? null,
    humidity_percent: raw.current?.relative_humidity_2m ?? null,
    precipitation_mm: raw.current?.precipitation ?? 0,
    wind_kmh: raw.current?.wind_speed_10m ?? null,
    rain_expected_36h: next36Hours.some((item) => item.rain >= 1),
    fetched_at: new Date().toISOString(),
  };
  await service.from("weather_cache").upsert({ lat_lng_key: key, data: snapshot, fetched_at: snapshot.fetched_at }, { onConflict: "lat_lng_key" });
  return snapshot;
}

async function logEvent(service: ServiceClient, userId: string, action: string, metadata: Record<string, unknown>) {
  await service.from("audit_logs").insert({ actor_id: userId, action, entity: "diagnoses", metadata });
}

async function setProgress(service: ServiceClient, id: string, userId: string, stage: string) {
  const { error } = await service.from("diagnosis_progress").upsert({ id, user_id: userId, stage }, { onConflict: "id" });
  if (error) console.warn("diagnosis progress update failed", error.message);
}

Deno.serve(async (request) => {
  if (request.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (request.method !== "POST") return jsonResponse({ error: "Method not allowed" }, 405);
  let serviceClient: ServiceClient | null = null;
  let progressId: string | null = null;
  let progressUserId: string | null = null;
  try {
    const jwt = (request.headers.get("Authorization") ?? "").replace(/^Bearer\s+/i, "");
    if (!jwt) return jsonResponse({ error: "Sign in to continue." }, 401);
    const url = requiredSecret("SUPABASE_URL");
    const anonKey = requiredSecret("SUPABASE_ANON_KEY");
    const serviceKey = requiredSecret("SUPABASE_SERVICE_ROLE_KEY");
    const geminiKey = requiredSecret("GEMINI_API_KEY");
    const caller = createClient(url, anonKey, { auth: { persistSession: false, autoRefreshToken: false } });
    const { data: auth, error: authError } = await caller.auth.getUser(jwt);
    if (authError || !auth.user) return jsonResponse({ error: "Your session has expired. Please sign in again." }, 401);
    const userId = auth.user.id;
    const userClient = createClient(url, anonKey, {
      auth: { persistSession: false, autoRefreshToken: false },
      global: { headers: { Authorization: `Bearer ${jwt}` } },
    });
    const service = createClient(url, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });
    serviceClient = service;
    const { data: profile, error: profileError } = await userClient.from("profiles")
      .select("role,preferred_language").eq("id", userId).maybeSingle();
    if (profileError) {
      console.error("diagnose-crop profile lookup failed", { userId, code: profileError.code, message: profileError.message });
      return jsonResponse({ code: "profile_lookup_failed", error: "We could not verify your account role. Please retry." }, 500);
    }
    if (!profile) return jsonResponse({ code: "profile_missing", error: "Your account profile is missing. Contact support to restore your Farmer profile." }, 403);
    const role = String(profile.role ?? "").trim().toLowerCase();
    if (role !== "farmer") return jsonResponse({ code: "wrong_role", role: role || null, error: `Crop diagnosis is for Farmer accounts. Current role: ${role || "not set"}.` }, 403);
    const body = requestSchema.safeParse(await request.json().catch(() => null));
    if (!body.success) return jsonResponse({ error: "Check your photo and crop selection, then try again." }, 400);
    if (body.data.crop_type === "unknown" && !body.data.crop_id) {
      return jsonResponse({ error: "Select the crop shown in the photo before starting a diagnosis." }, 400);
    }
    const imagePath = body.data.image_path;
    progressId = body.data.progress_id;
    progressUserId = userId;
    const cropId = body.data.crop_id ?? null;
    let cropType = body.data.crop_type;
    if (!imagePath.startsWith(userId + "/")) return jsonResponse({ error: "This photo does not belong to your account." }, 403);
    const { data: allowed, error: quotaError } = await service.rpc("consume_rate_limit", {
      p_user_id: userId, p_endpoint: "diagnose-crop", p_limit: 10, p_window_seconds: 3600,
    });
    if (quotaError) return jsonResponse({ error: "We could not start the diagnosis. Please retry shortly." }, 503);
    if (allowed !== true) return jsonResponse({ error: "You have reached the hourly diagnosis limit. Try again later." }, 429);

    let latitude: number | null = null;
    let longitude: number | null = null;
    if (cropId) {
      const { data: crop, error } = await userClient.from("crops")
        .select("id,crop_type,farms!inner(owner_id,latitude,longitude)")
        .eq("id", cropId).eq("farms.owner_id", userId).eq("farms.is_sample_data", false).eq("is_sample_data", false).single();
      if (error || !crop) return jsonResponse({ error: "That crop could not be found in your farm." }, 404);
      if (cropType !== "unknown" && crop.crop_type !== cropType) return jsonResponse({ error: "The selected crop does not match the saved crop." }, 400);
      cropType = crop.crop_type;
      const farm = Array.isArray(crop.farms) ? crop.farms[0] : crop.farms;
      latitude = farm?.latitude ?? null;
      longitude = farm?.longitude ?? null;
    }

    const { data: imageBlob, error: imageError } = await service.storage.from("leaf-images").download(imagePath);
    if (imageError || !imageBlob) return jsonResponse({ error: "We could not read this photo. Please upload it again." }, 400);
    if (imageBlob.size > 500 * 1024) return jsonResponse({ error: "The compressed photo exceeds 500 KB. Choose another image." }, 413);
    const bytes = new Uint8Array(await imageBlob.arrayBuffer());
    const mimeType = imageMime(bytes);
    if (!mimeType) return jsonResponse({ error: "Use a clear JPEG, PNG or WebP image." }, 415);
    const image = { mimeType, data: encodeBase64(bytes) };
    const language = profile.preferred_language === "ur" ? "Urdu" : "English";
    await setProgress(service, progressId, userId, "checking_image");
    const gate = gateSchema.parse(await askGemini(geminiKey, IMAGE_GATE_PROMPT_V2, gateResponseSchema, image, `Selected crop: ${cropType}. Reply language: ${language}.`));
    if (!gate.is_plant || !gate.leaf_visible || gate.image_quality === "poor") {
      await logEvent(service, userId, "diagnosis.image_rejected", { image_quality: gate.image_quality, is_plant: gate.is_plant });
      return jsonResponse({
        is_plant: gate.is_plant, leaf_visible: gate.leaf_visible, image_quality: gate.image_quality, rejected: true,
        user_message: !gate.is_plant || !gate.leaf_visible
          ? (profile.preferred_language === "ur" ? "براہِ کرم پودے یا فصل کے پتے کی تصویر بھیجیں۔" : "Please photograph a plant or crop leaf.")
          : (profile.preferred_language === "ur" ? "ایک پتے کی صاف تصویر دن کی روشنی میں قریب سے لیں۔" : "Please photograph a single leaf close up in daylight."),
      });
    }

    const selection = userClient.from("diseases_kb")
      .select("id,crop_type,name_en,name_ur,symptoms,organic_treatment,chemical_treatment,prevention,source_reference,pathogen_scientific_name,treatment_approved_by,treatment_approved_at,source_name,source_verified,spreading_nature,agronomist_review_status,is_verified")
      .eq("is_sample_data", false).neq("agronomist_review_status", "rejected")
      .or("source_verified.eq.true,is_verified.eq.true");
    const { data: rows, error: kbError } = cropType === "unknown" ? await selection : await selection.eq("crop_type", cropType);
    if (kbError) return jsonResponse({ error: "Disease references are temporarily unavailable. Please retry." }, 503);
    const candidates = (rows as DiseaseRow[]).filter((row) => !!row.source_reference?.trim());
    const byId = new Map(candidates.map((row) => [row.id, row]));
    const candidateText = candidates.map((row) => row.id + " | " + row.name_en + " | Pathogen: " + (row.pathogen_scientific_name ?? "not recorded") + " | Symptoms: " + (row.symptoms || "not recorded") + " | Spreading: " + (row.spreading_nature ?? "not recorded") + " | Source: " + row.source_reference).join("\n");
    const prompt = DIAGNOSIS_PROMPT_V2 + "\nCrop: " + cropType + "\nReply language: " + language +
      "\nCandidate diseases from source-verified or agronomist-reviewed, non-sample knowledge-base records (the only disease IDs allowed):\n" + candidateText;
    await setProgress(service, progressId, userId, "analysing_leaf");
    const modelResult = diagnosisSchema.parse(await askGemini(geminiKey, prompt, diagnosisResponseSchema, image, "Assess only visible plant symptoms."));
    const predictions = modelResult.predictions
      .sort((a, b) => b.confidence - a.confidence)
      .slice(0, 3)
      .map((prediction) => {
        const row = byId.get(prediction.disease_id);
        const category = visualCategories[prediction.disease_id];
        const supported = !!row || !!category;
        return {
          disease_id: row?.id ?? (supported ? prediction.disease_id : "uncertain"),
          disease_name: row ? diseaseText(row, profile.preferred_language, "name")
            : (category ?? visualCategories.uncertain)[profile.preferred_language === "ur" ? 1 : 0],
          confidence: supported ? prediction.confidence : 0,
          visible_evidence: prediction.visible_evidence,
          pathogen_scientific_name: row?.pathogen_scientific_name ?? null,
          source_reference: row?.source_reference ?? "",
          source_name: row?.source_name ?? null,
          source_verified: row?.source_verified ?? false,
          spreading_nature: row?.spreading_nature ?? null,
          agronomist_review_status: row?.agronomist_review_status ?? "pending",
        };
      });
    if (!predictions.length) predictions.push({
      disease_id: "uncertain", disease_name: visualCategories.uncertain[profile.preferred_language === "ur" ? 1 : 0],
      confidence: 0, visible_evidence: [], pathogen_scientific_name: null, source_reference: "",
      source_name: null, source_verified: false, spreading_nature: null, agronomist_review_status: "pending",
    });
    const top = predictions[0];
    const confidence = top.confidence;
    const confidenceBand = confidence >= 0.75 ? "likely" : confidence >= 0.5 ? "possible" : "uncertain";
    // Do not treat model-authored confidence as calibrated until field-photo
    // evaluation has established per-crop thresholds against expert labels.
    const status = "ai_only";
    const disease = byId.get(top.disease_id) ?? null;
    let treatmentApproved = false;
    if (disease?.treatment_approved_by && disease.treatment_approved_at) {
      const { data: approver } = await service.from("profiles").select("role")
        .eq("id", disease.treatment_approved_by).maybeSingle();
      treatmentApproved = approver?.role === "expert" && disease.is_verified && disease.agronomist_review_status === "approved";
    }
    await setProgress(service, progressId, userId, "checking_weather");
    let weather: Record<string, unknown> = { unavailable: true };
    if (latitude !== null && longitude !== null) {
      try { weather = await weatherSnapshot(service, latitude, longitude); } catch (error) { console.warn("weather snapshot unavailable", error); }
    }
    const rainExpected = weather.rain_expected_36h === true;
    const weatherNote = weather.unavailable
      ? (profile.preferred_language === "ur" ? "مقامی موسم دستیاب نہیں۔ اسپرے سے پہلے حالات دیکھیں۔" : "Local weather is unavailable. Check conditions before spraying.")
      : rainExpected
        ? (profile.preferred_language === "ur" ? "اگلے 36 گھنٹوں میں بارش متوقع ہے؛ اسپرے سے پہلے موسم دوبارہ دیکھیں۔" : "Rain is expected within 36 hours; check conditions again before spraying.")
        : (profile.preferred_language === "ur" ? "اگلے 36 گھنٹوں میں نمایاں بارش متوقع نہیں۔ اسپرے سے پہلے مقامی حالات دیکھیں۔" : "No significant rain is expected in the next 36 hours. Check local conditions before spraying.");
    const generalAdvice = profile.preferred_language === "ur"
      ? "تشخیص غیر یقینی ہے۔ پودے کا مشاہدہ کریں اور زرعی ماہر سے رابطہ کریں۔"
      : "The diagnosis is uncertain. Monitor the plant and ask an agriculture expert.";
    const diseaseSpecific = disease != null && top.disease_id !== "healthy";
    const healthyAdvice = profile.preferred_language === "ur"
      ? "تصویر میں بیماری کی واضح علامت نہیں ملی۔ فصل کی معمول کی نگرانی جاری رکھیں۔"
      : "No clear disease sign was found. Continue routine crop monitoring.";
    await setProgress(service, progressId, userId, "preparing_advice");
    const treatments = {
      organic: !diseaseSpecific || !treatmentApproved || confidence < 0.5
        ? (top.disease_id === "healthy" ? healthyAdvice : generalAdvice) : diseaseText(disease, profile.preferred_language, "organic"),
      chemical: !diseaseSpecific || !treatmentApproved || confidence < 0.5 ? "" : diseaseText(disease, profile.preferred_language, "chemical"),
      prevention: !diseaseSpecific || !treatmentApproved || confidence < 0.5
        ? (top.disease_id === "healthy" ? healthyAdvice : generalAdvice) : diseaseText(disease, profile.preferred_language, "prevention"),
      source_reference: disease?.source_reference ?? "",
    };
    const noCandidateLimitation = profile.preferred_language === "ur"
      ? "اس فصل کے لیے تصدیق شدہ ماخذ سے کوئی بیماری امیدوار دستیاب نہیں۔"
      : "No source-verified disease candidate is available for this crop.";
    const missingSymptomSource = disease && !disease.symptoms.trim()
      ? (profile.preferred_language === "ur"
        ? "اس بیماری کے ماخذ میں علامات درج نہیں؛ نتیجے کی ماہر سے تصدیق ضروری ہے۔"
        : "The cited source does not list symptoms for this disease; an expert should verify the visual match.")
      : null;
    const limitations = [
      ...(candidates.length === 0 ? [noCandidateLimitation] : []),
      ...(missingSymptomSource ? [missingSymptomSource] : []),
      profile.preferred_language === "ur" ? "یہ تصویر پر مبنی مصنوعی ذہانت کی رائے ہے، لیبارٹری کی تصدیق نہیں۔" : "This is an AI suggestion from a photo, not a laboratory-confirmed diagnosis.",
      profile.preferred_language === "ur" ? "کیمیائی استعمال سے پہلے مقامی محکمہ زراعت اور پروڈکٹ لیبل سے تصدیق کریں۔" : "Confirm any chemical use with your local agriculture extension office and the product label.",
      ...modelResult.limitations.filter((item) =>
        !/no valid candidate disease ids|no candidate disease ids/i.test(item) &&
        !(candidates.length > 0 && /candidate/i.test(item))),
    ].slice(0, 8);
    const aiResult = {
      is_plant: true, crop_type: cropType, image_quality: gate.image_quality, predictions, severity: modelResult.severity,
      affected_area_estimate_percent: modelResult.affected_area_estimate_percent, reasoning_summary: modelResult.reasoning_summary,
      limitations, needs_expert_review: true, confidence_band: confidenceBand, weather_note: weatherNote,
      treatment_approved: treatmentApproved && diseaseSpecific && confidence >= 0.5, treatments,
    };
    const { data: saved, error: saveError } = await service.from("diagnoses").insert({
      farmer_id: userId, crop_id: cropId, image_path: imagePath, ai_result: aiResult,
      top_disease_id: disease?.id ?? null, confidence, severity: modelResult.severity, status,
      weather_snapshot: weather, model_version: DIAGNOSIS_MODEL_VERSION, prompt_version: PROMPT_VERSION,
    }).select("id,created_at").single();
    if (saveError || !saved) return jsonResponse({ error: "We could not save the diagnosis. Please retry." }, 500);
    await logEvent(service, userId, "diagnosis.created", {
      diagnosis_id: saved.id, confidence, confidence_band: confidenceBand, prompt_version: PROMPT_VERSION, model_version: DIAGNOSIS_MODEL_VERSION,
    });
    return jsonResponse({
      id: saved.id, created_at: saved.created_at, image_path: imagePath, ...aiResult,
      confidence, status, weather_snapshot: weather, prompt_version: PROMPT_VERSION, model_version: DIAGNOSIS_MODEL_VERSION,
    });
  } catch (error) {
    console.error("diagnose-crop failed", error);
    if (error instanceof GeminiServiceError) {
      const message = error.kind === "timeout"
        ? "Gemini image analysis took too long. Please retry in a moment."
        : error.status === 429
          ? "Gemini is busy right now. Please wait a moment and retry."
          : "Gemini could not analyse this image right now. Please retry shortly.";
      return jsonResponse({ code: "gemini_error", status: error.status, error: message }, error.status);
    }
    return jsonResponse({ error: "We could not complete the diagnosis. Check your connection and retry." }, 503);
  } finally {
    if (serviceClient && progressId && progressUserId) {
      await serviceClient.from("diagnosis_progress").delete().eq("id", progressId).eq("user_id", progressUserId);
    }
  }
});
