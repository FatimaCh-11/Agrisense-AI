import { createClient } from "npm:@supabase/supabase-js@2.49.1";
import { z } from "npm:zod@3.23.8";
import { corsHeaders, fetchWithRetry, jsonResponse, requiredSecret } from "../_shared/http.ts";
import { ADMIN_REPORT_PROMPT_V1, ADMIN_REPORT_PROMPT_VERSION, MODEL_VERSION } from "../_shared/prompts.ts";

const requestSchema = z.object({
  from: z.string().regex(/^\d{4}-\d{2}-\d{2}$/),
  to: z.string().regex(/^\d{4}-\d{2}-\d{2}$/),
  timezone_offset_minutes: z.number().int().min(-720).max(840),
  language: z.enum(["en", "ur"]),
  generate_ai_report: z.boolean().default(false),
}).strict();

type Row = Record<string, any>;
type ServiceClient = ReturnType<typeof createClient<any>>;

async function readPages(
  service: ServiceClient,
  table: string,
  selection: string,
  from: string,
  until: string,
): Promise<Row[]> {
  const result: Row[] = [];
  for (let offset = 0; ; offset += 1000) {
    const { data, error } = await service.from(table).select(selection)
      .gte("created_at", from).lt("created_at", until)
      .order("created_at", { ascending: true }).range(offset, offset + 999);
    if (error) throw error;
    result.push(...(data ?? []));
    if ((data ?? []).length < 1000) break;
  }
  return result;
}

async function readAll(service: ServiceClient, table: string, selection: string): Promise<Row[]> {
  const result: Row[] = [];
  for (let offset = 0; ; offset += 1000) {
    const { data, error } = await service.from(table).select(selection)
      .order("created_at", { ascending: true }).range(offset, offset + 999);
    if (error) throw error;
    result.push(...(data ?? []));
    if ((data ?? []).length < 1000) break;
  }
  return result;
}

async function rowsByIds(
  service: ServiceClient,
  table: string,
  selection: string,
  column: string,
  ids: string[],
): Promise<Row[]> {
  const result: Row[] = [];
  for (let offset = 0; offset < ids.length; offset += 200) {
    const { data, error } = await service.from(table).select(selection)
      .in(column, ids.slice(offset, offset + 200));
    if (error) throw error;
    result.push(...(data ?? []));
  }
  return result;
}

Deno.serve(async (request) => {
  if (request.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (request.method !== "POST") return jsonResponse({ error: "Method not allowed" }, 405);
  try {
    const jwt = (request.headers.get("Authorization") ?? "").replace(/^Bearer\s+/i, "");
    if (!jwt) return jsonResponse({ error: "Sign in to continue." }, 401);
    const url = requiredSecret("SUPABASE_URL"), anon = requiredSecret("SUPABASE_ANON_KEY"), serviceKey = requiredSecret("SUPABASE_SERVICE_ROLE_KEY");
    const caller = createClient(url, anon, { auth: { persistSession: false, autoRefreshToken: false } });
    const { data: auth, error: authError } = await caller.auth.getUser(jwt);
    if (authError || !auth.user) return jsonResponse({ error: "Your session has expired. Sign in again." }, 401);
    const parsed = requestSchema.safeParse(await request.json().catch(() => null));
    if (!parsed.success) return jsonResponse({ error: "Choose a valid report date range and language." }, 400);
    const fromDateUtc = new Date(`${parsed.data.from}T00:00:00.000Z`);
    const toDateUtc = new Date(`${parsed.data.to}T00:00:00.000Z`);
    if (!Number.isFinite(fromDateUtc.getTime()) || !Number.isFinite(toDateUtc.getTime()) || fromDateUtc.toISOString().slice(0, 10) !== parsed.data.from || toDateUtc.toISOString().slice(0, 10) !== parsed.data.to) {
      return jsonResponse({ error: "The report range must be valid and no longer than one year." }, 400);
    }
    const offsetMs = parsed.data.timezone_offset_minutes * 60000;
    const start = new Date(fromDateUtc.getTime() - offsetMs);
    const end = new Date(toDateUtc.getTime() - offsetMs);
    if (end < start || (end.getTime() - start.getTime()) / 86400000 > 365) {
      return jsonResponse({ error: "The report range must be valid and no longer than one year." }, 400);
    }
    const service = createClient(url, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });
    const { data: profile } = await service.from("profiles").select("role").eq("id", auth.user.id).single();
    if (profile?.role !== "admin") return jsonResponse({ error: "Administrator access is required." }, 403);
    const endpoint = parsed.data.generate_ai_report ? "admin-ai-report" : "admin-report";
    const { data: allowed, error: rateError } = await service.rpc("consume_rate_limit", {
      p_user_id: auth.user.id, p_endpoint: endpoint,
      p_limit: parsed.data.generate_ai_report ? 3 : 60, p_window_seconds: 3600,
    });
    if (rateError) throw rateError;
    if (!allowed) return jsonResponse({ error: "You have reached the hourly report limit." }, 429);

    const until = new Date(end.getTime() + 86400000).toISOString();
    const from = start.toISOString();
    const [userRows, diagnoses] = await Promise.all([
      readAll(service, "profiles", "id,role,created_at"),
      readPages(service, "diagnoses", "id,farmer_id,crop_id,top_disease_id,created_at,status,severity,confidence", from, until),
    ]);
    const reviews = await rowsByIds(service, "expert_reviews", "diagnosis_id,verdict,created_at", "diagnosis_id", diagnoses.map((row) => row.id));
    const cropIds = [...new Set(diagnoses.map((row) => row.crop_id).filter((id): id is string => typeof id === "string"))];
    const diseaseIds = [...new Set(diagnoses.map((row) => row.top_disease_id).filter((id): id is string => typeof id === "string"))];
    const farmerIds = [...new Set(diagnoses.map((row) => row.farmer_id).filter((id): id is string => typeof id === "string"))];
    const [crops, diseases, farmerProfiles] = await Promise.all([
      rowsByIds(service, "crops", "id,crop_type,farm_id", "id", cropIds),
      rowsByIds(service, "diseases_kb", "id,crop_type,name_en,name_ur", "id", diseaseIds),
      rowsByIds(service, "profiles", "id,district", "id", farmerIds),
    ]);
    const farmIds = [...new Set(crops.map((row) => row.farm_id).filter((id): id is string => typeof id === "string"))];
    const farms = await rowsByIds(service, "farms", "id,latitude,longitude,district", "id", farmIds);
    const cropById = new Map(crops.map((row) => [row.id, row]));
    const diseaseById = new Map(diseases.map((row) => [row.id, row]));
    const farmerById = new Map(farmerProfiles.map((row) => [row.id, row]));
    const farmById = new Map(farms.map((row) => [row.id, row]));

    const usersByRole = { farmer: 0, expert: 0, admin: 0 };
    for (const row of userRows) if (row.role in usersByRole) usersByRole[row.role as keyof typeof usersByRole]++;
    const daily = new Map<string, number>();
    const byCrop = new Map<string, number>();
    const byDistrict = new Map<string, number>();
    const byDisease = new Map<string, number>();
    const mapAgg = new Map<string, { latitude: number; longitude: number; count: number; district: string; crop_type: string; disease: string; high_severity_count: number }>();
    let pendingReviews = 0, requestedOrReviewed = 0, totalConfidence = 0;
    for (const diagnosis of diagnoses) {
      const day = new Date(Date.parse(diagnosis.created_at) + offsetMs).toISOString().slice(0, 10);
      daily.set(day, (daily.get(day) ?? 0) + 1);
      if (diagnosis.status === "pending_review") pendingReviews++;
      if (diagnosis.status !== "ai_only") requestedOrReviewed++;
      totalConfidence += Number(diagnosis.confidence ?? 0);
      const crop = cropById.get(diagnosis.crop_id) ?? {};
      const farm = farmById.get(crop.farm_id) ?? {};
      const district = String(farm.district ?? farmerById.get(diagnosis.farmer_id)?.district ?? "Unknown");
      const cropType = String(crop.crop_type ?? "unknown");
      byCrop.set(cropType, (byCrop.get(cropType) ?? 0) + 1);
      byDistrict.set(district, (byDistrict.get(district) ?? 0) + 1);
      const disease = diseaseById.get(diagnosis.top_disease_id) ?? {};
      const diseaseName = String(disease.name_en ?? "Unclassified / unknown");
      const diseaseKey = `${diseaseName}|${cropType}`;
      byDisease.set(diseaseKey, (byDisease.get(diseaseKey) ?? 0) + 1);
      const lat = Number(farm.latitude), lng = Number(farm.longitude);
      if (Number.isFinite(lat) && Number.isFinite(lng)) {
        // Round to roughly kilometre precision and aggregate; do not return farm or farmer identifiers.
        const latitude = Math.round(lat * 100) / 100, longitude = Math.round(lng * 100) / 100;
        const key = `${latitude}|${longitude}|${district}|${cropType}|${diseaseName}`;
        const point = mapAgg.get(key) ?? { latitude, longitude, count: 0, district, crop_type: cropType, disease: diseaseName, high_severity_count: 0 };
        point.count++;
        if (diagnosis.severity === "high") point.high_severity_count++;
        mapAgg.set(key, point);
      }
    }
    const dayCounts = [];
    for (let date = new Date(fromDateUtc); date <= toDateUtc; date.setUTCDate(date.getUTCDate() + 1)) {
      const key = date.toISOString().slice(0, 10);
      dayCounts.push({ date: key, count: daily.get(key) ?? 0 });
    }
    const confirmed = reviews.filter((row) => row.verdict === "confirmed").length;
    const reviewed = reviews.length;
    const analytics = {
      total_users: userRows.length,
      farmers: usersByRole.farmer,
      experts: usersByRole.expert,
      admins: usersByRole.admin,
      total_diagnoses: diagnoses.length,
      pending_reviews: pendingReviews,
      review_rate: diagnoses.length ? Math.round(requestedOrReviewed * 1000 / diagnoses.length) / 10 : 0,
      agreement_rate: reviewed ? Math.round(confirmed * 1000 / reviewed) / 10 : 0,
      review_count: reviewed,
      average_confidence: diagnoses.length ? Math.round(totalConfidence * 1000 / diagnoses.length) / 1000 : 0,
      diagnoses_over_time: dayCounts,
      by_disease: [...byDisease].map(([label, count]) => ({ label, count })).sort((a, b) => b.count - a.count).slice(0, 10),
      by_crop: [...byCrop].map(([label, count]) => ({ label, count })).sort((a, b) => b.count - a.count),
      by_district: [...byDistrict].map(([label, count]) => ({ label, count })).sort((a, b) => b.count - a.count),
      outbreak_cells: [...mapAgg.values()].sort((a, b) => b.count - a.count),
    };

    let aiReport: string | null = null;
    if (parsed.data.generate_ai_report) {
      const fallback = parsed.data.language === "ur"
        ? `منتخب مدت میں ${diagnoses.length} تشخیصیں اور ${reviewed} ماہر کے جائزے درج ہوئے۔ ماہرین نے ${confirmed} نتائج کی تصدیق کی۔ یہ مجموعی اعداد ہیں؛ بیماری کی وجوہات یا حقیقی پھیلاؤ کی تصدیق کے لیے مقامی معائنہ ضروری ہے۔`
        : `${diagnoses.length} diagnoses and ${reviewed} expert reviews were recorded in the selected period. Experts confirmed ${confirmed} reviewed results. These aggregate counts do not establish causes or prove an outbreak; field verification is needed.`;
      try {
        const key = requiredSecret("GEMINI_API_KEY");
        const response = await fetchWithRetry(`https://generativelanguage.googleapis.com/v1beta/models/${MODEL_VERSION}:generateContent`, {
          method: "POST",
          headers: { "Content-Type": "application/json", "x-goog-api-key": key },
          body: JSON.stringify({
            systemInstruction: { parts: [{ text: `${ADMIN_REPORT_PROMPT_V1}\nPrompt version: ${ADMIN_REPORT_PROMPT_VERSION}\nRequested language: ${parsed.data.language}.` }] },
            contents: [{ role: "user", parts: [{ text: JSON.stringify({
              date_range: { from: parsed.data.from, to: parsed.data.to },
              aggregate_statistics: {
                total_diagnoses: analytics.total_diagnoses,
                pending_reviews: analytics.pending_reviews,
                review_rate_percent: analytics.review_rate,
                expert_review_count: analytics.review_count,
                ai_expert_agreement_percent: analytics.agreement_rate,
                average_ai_confidence: analytics.average_confidence,
                diagnoses_by_disease_and_crop: analytics.by_disease,
                diagnoses_by_crop: analytics.by_crop,
                diagnoses_by_district: analytics.by_district,
                diagnoses_by_day: analytics.diagnoses_over_time,
              },
            }) }] }],
            generationConfig: { maxOutputTokens: 700 },
          }),
        });
        if (response.ok) {
          const result = await response.json();
          aiReport = result?.candidates?.[0]?.content?.parts?.map((part: { text?: string }) => part.text ?? "").join("\n").trim() || fallback;
        } else aiReport = fallback;
      } catch (_) { aiReport = fallback; }
      await service.from("audit_logs").insert({
        actor_id: auth.user.id,
        action: "admin.aggregate_ai_report_generated",
        entity: "diagnoses",
        metadata: { from: parsed.data.from, to: parsed.data.to, prompt_version: ADMIN_REPORT_PROMPT_VERSION, model_version: MODEL_VERSION, diagnosis_count: diagnoses.length, review_count: reviewed },
      });
    }
    return jsonResponse({ ...analytics, ai_report: aiReport });
  } catch (error) {
    console.error("admin-report failed", error);
    return jsonResponse({ error: "Could not load the administrator report." }, 503);
  }
});
