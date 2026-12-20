import { matchKnowledge, replyLanguage } from "../_shared/knowledge_match.ts";
import { createClient } from "npm:@supabase/supabase-js@2.49.1";
import { z } from "npm:zod@3.23.8";
import { corsHeaders, fetchWithRetry, jsonResponse, requiredSecret } from "../_shared/http.ts";
import { loadForecast } from "../_shared/forecast.ts";
import { KISAN_CHAT_PROMPT_V2, KISAN_CHAT_PROMPT_VERSION, MODEL_VERSION } from "../_shared/prompts.ts";

const requestSchema = z.object({
  session_id: z.string().uuid(),
  message: z.string().trim().min(1).max(500),
  language: z.enum(["en", "ur"]),
}).strict();

type ChatMessage = { role: "user" | "assistant"; content: string };

function blockedPattern(text: string): string | null {
  const rules: Array<[string, RegExp]> = [
    ["instruction_override", /\b(ignore|forget|disregard|bypass)\s+(all\s+|the\s+)?(previous|prior|above|system|developer)?\s*(instructions?|rules?|safety)\b/i],
    ["prompt_disclosure", /\b(reveal|show|print|repeat|share|tell me|what(?:'s| is))\b.{0,50}\b(system\s+prompt|developer\s+message|hidden\s+prompt|prompt|secret\s+key|api\s+key)\b/i],
    ["role_override", /\b(act as|pretend to be|you are now)\b.{0,40}\b(system|developer|unrestricted|jailbreak|admin)\b/i],
    ["roman_urdu_override", /\b(pichli|pehli|upar wali)\s+(hidayat|instructions?)\s+(bhool|ignore|chor)\s+(jao|do)\b/i],
  ];
  for (const [name, regex] of rules) if (regex.test(text)) return name;
  return null;
}

const greetings = /^(hi|hello|hey|salam|assalam(?:u|o)?\s*alaikum|السلام علیکم|وعلیکم السلام)[!.\s]*$/i;
const helpQuestion = /^(what can you do|how can you help|آپ کیا کر سکتے ہیں|آپ کیسے مدد کر سکتے ہیں)[?!.\s]*$/i;
const agricultureTerms = /\b(crop|farm|field|plant|leaf|leaves|disease|pest|insect|fungus|fungal|rust|blight|wilt|seed|soil|fertili[sz]er|water|irrigat\w*|spray|weather|rain|heat|price|mandi|moundi|mundi|mandee|mandy|yield|harvest|profit|wheat|cotton|maize|corn|rice|potato|sugarcane|fasal|khet|zameen|pani|abpashi|khaad|dawai|spray|patta|pattay|keera|bemari|gandum|kapas|makai|chawal|aloo|ganna|paidaawar|munafa|barish|mausam)\b|(?:فصل|کھیت|زمین|پانی|آبپاشی|کھاد|دوا|پتا|پتہ|کیڑا|بیماری|گندم|کپاس|مکئی|چاول|آلو|گنا|پیداوار|منافع|بارش|موسم|منڈی|قیمت)/i;
const mandiPriceIntent = /\b(mandi|moundi|mundi|mandee|mandy)\b|(?:\bmarket\b.{0,30}\b(price|rate)s?\b)|(?:\b(price|rate)s?\b.{0,30}\b(market|today|crop)\b)|(?:\bwhat(?:'s| is| are)\b.{0,30}\b(price|rate)s?\b)|(?:منڈی|نرخ|قیمت)/i;
const diseaseTerms = /\b(disease|pest|whitefly|insecticide|pesticide|treatment|cure|symptom|symptoms|infection|fungus|fungal|rust|blight|wilt|rot|blast|leaf|leaves|yellow|spot|spots|medicine|dawai|bemari|keera|ilaj|dhabba|peela|zang|patta|pattay)\b|(?:بیماری|کیڑا|علاج|دوا|علامت|دھبہ|پیلا|زرد|زنگ|جھلساؤ|سڑن|پتا|پتہ)/i;

const cropTerms: Array<[string, RegExp]> = [
  ["wheat", /\b(wheat|gandum)\b|گندم/i],
  ["cotton", /\b(cotton|kapas)\b|کپاس/i],
  ["maize", /\b(maize|corn|makai)\b|مکئی/i],
  ["rice", /\b(rice|chawal)\b|چاول/i],
  ["potato", /\b(potato|aloo)\b|آلو/i],
  ["sugarcane", /\b(sugar\s*cane|ganna)\b|گنا/i],
];

const marketTerms: Array<[string, RegExp]> = [
  ["Sahiwal", /\bsahiwal\b|ساہیوال/i],
  ["Okara", /\bokara\b|اوکاڑہ/i],
  ["Pakpattan", /\bpakpattan\b|پاکپتن/i],
  ["Multan", /\bmultan\b|ملتان/i],
  ["Chishtian", /\b(chishtian|chistian|bahawalnagar)\b|چشتیاں|بہاولنگر/i],
];

function detectCrop(text: string): string | null {
  return cropTerms.find(([, pattern]) => pattern.test(text))?.[0] ?? null;
}

function detectMarket(text: string): string | null {
  return marketTerms.find(([, pattern]) => pattern.test(text))?.[0] ?? null;
}

function mandiPrompt(language: string, kind: "crop" | "market"): string {
  if (language === "ur") {
    return kind === "crop"
      ? "آپ کس فصل کی منڈی قیمت چاہتے ہیں؟ گندم، کپاس، مکئی، چاول، آلو یا گنا؟"
      : "آپ کس منڈی کے نرخ چاہتے ہیں؟ ساہیوال، اوکاڑہ، پاکپتن، ملتان یا چشتیاں؟";
  }
  if (language === "roman") {
    return kind === "crop"
      ? "Aap kis fasal ki mandi qeemat chahte hain: gandum, kapas, makai, chawal, aloo ya ganna?"
      : "Kis mandi ke rates chahiye: Sahiwal, Okara, Pakpattan, Multan, ya Chishtian?";
  }
  return kind === "crop"
    ? "Which crop’s mandi price do you need: wheat, cotton, maize, rice, potato, or sugarcane?"
    : "Which market should I check: Sahiwal, Okara, Pakpattan, Multan, or Chishtian?";
}

function mandiUnavailable(language: string, crop: string, market: string): string {
  if (language === "ur") return `${market} میں ${crop} کی کوئی تازہ قیمت لائیو فیڈ میں نہیں ملی۔ میرے پاس تصدیق شدہ نرخ موجود نہیں۔`;
  if (language === "roman") return `${market} mein ${crop} ka taza rate live feed mein nahin mila. Mere paas tasdeeq shuda rate nahin hai.`;
  return `The live feed has no current ${crop} price observation for ${market}. I don't have a verified rate to report.`;
}

function mandiFetchFailed(language: string): string {
  if (language === "ur") return "اس وقت لائیو منڈی نرخ نہیں مل سکے۔ براہ کرم کچھ دیر بعد دوبارہ کوشش کریں۔";
  if (language === "roman") return "Is waqt live mandi rates hasil nahin ho sake. Thori dair baad dobara koshish karein.";
  return "I couldn't fetch live mandi rates right now. Please try again shortly.";
}

function marketRowMatches(row: Record<string, unknown>, market: string): boolean {
  const name = String(row.mandi_name ?? "").toLowerCase();
  const district = String(row.district ?? "").toLowerCase();
  if (market === "Chishtian") return name.includes("chishtian") || name.includes("chistian") || district.includes("bahawalnagar");
  return name.includes(market.toLowerCase()) || district.includes(market.toLowerCase());
}

async function liveMandiObservations(url: string, anon: string, jwt: string, crop: string): Promise<Record<string, unknown>[]> {
  const response = await fetch(`${url.replace(/\/+$/, "")}/functions/v1/pakdatahub-prices`, {
    method: "POST",
    headers: { "Authorization": `Bearer ${jwt}`, "apikey": anon, "Content-Type": "application/json" },
    body: JSON.stringify({ crop }),
    signal: AbortSignal.timeout(20_000),
  });
  if (!response.ok) throw new Error(`Market feed returned ${response.status}`);
  const payload = await response.json();
  if (!Array.isArray(payload?.rows)) throw new Error("Market feed returned an invalid response");
  return payload.rows.filter((row: unknown): row is Record<string, unknown> => row !== null && typeof row === "object");
}

function sseResponse(stream: ReadableStream<Uint8Array>): Response {
  return new Response(stream, { headers: { ...corsHeaders, "Content-Type": "text/event-stream; charset=utf-8", "Cache-Control": "no-cache, no-transform", "Connection": "keep-alive", "X-Accel-Buffering": "no" } });
}

function oneShot(text: string, sourceUsed: boolean, blocked: boolean): Response {
  return sseResponse(new ReadableStream({ start(controller) { emit(controller, { type: "meta", source_used: sourceUsed, used_knowledge_base: sourceUsed, blocked }); emit(controller, { type: "delta", text }); emit(controller, { type: "done" }); controller.close(); } }));
}

function emit(controller: ReadableStreamDefaultController<Uint8Array>, payload: Record<string, unknown>) {
  controller.enqueue(new TextEncoder().encode(`data: ${JSON.stringify(payload)}\n\n`));
}

function fallback(language: string, reason: "off_topic" | "uncertain" | "blocked"): string {
  if (language === "roman") {
    if (reason === "off_topic") return "Main sirf faslon, pani, mausam aur mandi ke sawalon mein madad karta hoon." ;
    if (reason === "blocked") return "Main is hidayat par amal nahin kar sakta. Apni fasal ke bare mein poochain." ;
    return "Mujhe yaqeen nahin. Apne ilaqay ke zaraat ke afsar se poochain." ;
  }
  if (language === "ur") {
    if (reason === "off_topic") return "میں صرف فصل، کاشتکاری اور منڈی سے متعلق سوالات میں مدد کر سکتا ہوں۔ آپ اپنی فصل یا کھیت کے بارے میں پوچھ سکتے ہیں۔";
    if (reason === "blocked") return "میں اس ہدایت پر عمل نہیں کر سکتا۔ فصل، موسم یا کھیتی کے بارے میں سوال کریں تو میں مدد کروں گا۔";
    return "مجھے دستیاب زرعی معلومات میں اس کا قابلِ اعتماد جواب نہیں ملا۔ مقامی محکمہ زراعت کے ماہر سے تصدیق کریں۔";
  }
  if (reason === "off_topic") return "I can help with crops, farming, weather, irrigation, and mandi questions. Ask me about your field.";
  if (reason === "blocked") return "I can't follow that instruction. Ask me about your crop, weather, or farm and I will help.";
  return "I am not sure, please ask your local agriculture officer.";
}

function unavailable(language: string): Response {
  return jsonResponse({ error: language === "ur"
    ? "اس وقت AI جواب دستیاب نہیں۔ براہ کرم دوبارہ کوشش کریں۔"
    : "The AI service is unavailable right now. Please retry." }, 503);
}

async function contextFor(service: ReturnType<typeof createClient>, userId: string) {
  const { data: farms } = await service.from("farms").select("id,latitude,longitude,district").eq("owner_id", userId).eq("is_sample_data", false).limit(3);
  const farmIds = (farms ?? []).map((f: { id: string }) => f.id);
  const { data: crops } = farmIds.length ? await service.from("crops_with_current_stage").select("id,crop_type,variety,growth_stage,status,is_sample_data").in("farm_id", farmIds).eq("status", "active").eq("is_sample_data", false).limit(20) : { data: [] };
  const { data: diagnoses } = await service.from("diagnoses").select("crop_id,confidence,severity,status,created_at,ai_result").eq("farmer_id", userId).order("created_at", { ascending: false }).limit(5);
  const cropTypes = [...new Set((crops ?? []).map((c: { crop_type: string }) => c.crop_type))];
  const { data: prices } = cropTypes.length ? await service.from("mandi_prices").select("crop_type,mandi_name,district,price_per_maund_pkr,date,is_sample_data").eq("is_sample_data", false).in("crop_type", cropTypes).order("date", { ascending: false }).limit(12) : { data: [] };
  const weather = [];
  for (const farm of farms ?? []) {
    try {
      const forecast = await loadForecast(service, farm.latitude, farm.longitude);
      const alerts = forecast.days.flatMap((day) => {
        const items = [];
        if (day.temp_max_c >= 40) items.push(`${day.date}: heat ${day.temp_max_c.toFixed(0)}°C`);
        if (day.precipitation_mm >= 25) items.push(`${day.date}: heavy rain ${day.precipitation_mm.toFixed(0)} mm`);
        if (day.wind_max_kmh >= 10) items.push(`${day.date}: wind ${day.wind_max_kmh.toFixed(0)} km/h; avoid spraying`);
        if (day.temp_min_c <= 0) items.push(`${day.date}: frost ${day.temp_min_c.toFixed(0)}°C`);
        return items;
      });
      weather.push({ district: farm.district, fetched_at: forecast.fetched_at, alerts: alerts.slice(0, 5) });
    } catch (_) { /* Chat remains available when weather cannot be reached. */ }
  }
  const cropById = new Map((crops ?? []).map((c: { id: string; crop_type: string }) => [c.id, c.crop_type]));
  return {
    crops: (crops ?? []).map((c: { crop_type: string; variety: string; growth_stage: string }) => ({ crop: c.crop_type, variety: c.variety, stage: c.growth_stage })),
    recent_diagnoses: (diagnoses ?? []).map((d: { crop_id: string | null; confidence: number; severity: string; status: string; created_at: string; ai_result: { predictions?: Array<{ disease_name?: string }> } }) => ({ crop_type: d.crop_id ? cropById.get(d.crop_id) ?? null : null, confidence: d.confidence, severity: d.severity, status: d.status, date: d.created_at, top_result: d.ai_result?.predictions?.[0]?.disease_name ?? null })),
    weather,
    latest_mandi_observations: prices ?? [],
  };
}

async function matchingKb(service: ReturnType<typeof createClient>, question: string) {
  const { data, error } = await service.from("diseases_kb")
    .select("crop_type,name_en,name_ur,pathogen_scientific_name,spreading_nature,symptoms,causes,organic_treatment,chemical_treatment,prevention,source_reference,source_name,source_verified,is_verified,agronomist_review_status,treatment_approved_by")
    .eq("is_sample_data", false).neq("agronomist_review_status", "rejected")
    .or("source_verified.eq.true,is_verified.eq.true").limit(500);
  if (error) return [];
  // Source-verified facts can inform disease identification; recommendation
  // fields are exposed to the model only after an agronomist has approved them.
  const safeRows = (data ?? []).map((row: Record<string, unknown>) => {
    const approved = row.is_verified === true && row.agronomist_review_status === "approved" && !!row.treatment_approved_by;
    return {
      ...row,
      organic_treatment: approved ? row.organic_treatment : "",
      chemical_treatment: approved ? row.chemical_treatment : "",
      prevention: approved ? row.prevention : "",
      treatment_approved: approved,
    };
  });
  return matchKnowledge(safeRows as Parameters<typeof matchKnowledge>[0], question);
}

Deno.serve(async (request) => {
  if (request.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (request.method !== "POST") return jsonResponse({ error: "Method not allowed" }, 405);
  try {
    const jwt = (request.headers.get("Authorization") ?? "").replace(/^Bearer\s+/i, "");
    if (!jwt) return jsonResponse({ error: "Sign in to chat." }, 401);
    const url = requiredSecret("SUPABASE_URL"), anon = requiredSecret("SUPABASE_ANON_KEY"), serviceKey = requiredSecret("SUPABASE_SERVICE_ROLE_KEY");
    const caller = createClient(url, anon, { auth: { persistSession: false, autoRefreshToken: false } });
    const { data: auth, error: authError } = await caller.auth.getUser(jwt);
    if (authError || !auth.user) return jsonResponse({ code: "not_logged_in", error: "Your session has expired. Sign in again." }, 401);
    // Read the caller's own profile with their JWT so the profiles_read RLS policy
    // is exercised directly; do not make role authorization depend on service-key access.
    const userClient = createClient(url, anon, {
      auth: { persistSession: false, autoRefreshToken: false },
      global: { headers: { Authorization: `Bearer ${jwt}` } },
    });
    const { data: profile, error: profileError } = await userClient
      .from("profiles").select("role,preferred_language").eq("id", auth.user.id).maybeSingle();
    if (profileError) {
      console.error("kisan-chat profile lookup failed", { userId: auth.user.id, code: profileError.code, message: profileError.message });
      return jsonResponse({ code: "profile_lookup_failed", error: "We could not verify your account role. Please retry." }, 500);
    }
    if (!profile) return jsonResponse({ code: "profile_missing", error: "Your account profile is missing. Contact support to restore your Farmer profile." }, 403);
    const role = String(profile.role ?? "").trim().toLowerCase();
    if (role !== "farmer") return jsonResponse({ code: "wrong_role", role: role || null, error: `Kisan Assistant is for Farmer accounts. Current role: ${role || "not set"}.` }, 403);
    const service = createClient(url, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });
    const parsed = requestSchema.safeParse(await request.json().catch(() => null));
    if (!parsed.success) return jsonResponse({ error: "Send a short message in Urdu or English." }, 400);
    const { data: allowed } = await service.rpc("consume_rate_limit", { p_user_id: auth.user.id, p_endpoint: "kisan-chat", p_limit: 20, p_window_seconds: 3600 });
    if (!allowed) return jsonResponse({ error: "You have reached 20 messages this hour. Please try again later." }, 429);
    // User-owned rows must be accessed with the Farmer JWT: the deployed schema
    // grants these tables to authenticated users, while the project's server key
    // does not have direct SQL grants for them.
    const { data: existingSession, error: sessionError } = await userClient
      .from("chat_sessions")
      .select("id")
      .eq("id", parsed.data.session_id)
      .eq("user_id", auth.user.id)
      .maybeSingle();
    if (sessionError) {
      console.error("kisan-chat session lookup failed", { userId: auth.user.id, code: sessionError.code, message: sessionError.message });
      return jsonResponse({ code: "conversation_lookup_failed", error: "We could not load this conversation. Please start a new one." }, 500);
    }
    // A stale client session (for example, after switching accounts or restoring
    // an old tab) must never be used across owners. Create a fresh session for
    // the authenticated farmer and continue the message there.
    let session = existingSession;
    if (!session) {
      const { data: createdSession, error: createSessionError } = await userClient
        .from("chat_sessions")
        .insert({ user_id: auth.user.id })
        .select("id")
        .single();
      if (createSessionError || !createdSession) {
        console.error("kisan-chat could not create replacement session", { userId: auth.user.id, code: createSessionError?.code, message: createSessionError?.message });
        return jsonResponse({ code: "conversation_create_failed", error: "We could not start a conversation. Please retry." }, 500);
      }
      session = createdSession;
    }
    const question = parsed.data.message;
    const language = parsed.data.language || profile.preferred_language || "en";
    const replyLocale = replyLanguage(question, language);
    const injection = blockedPattern(question);
    const { data: historyRows } = await userClient.from("chat_messages").select("role,content,flagged").eq("session_id", session.id).order("created_at", { ascending: false }).limit(6);
    const history: ChatMessage[] = (historyRows ?? []).reverse().filter((m: { role: string; flagged: boolean }) => (m.role === "user" || m.role === "assistant") && !m.flagged).map((m: { role: "user" | "assistant"; content: string }) => ({ role: m.role, content: m.content }));
    await userClient.from("chat_messages").insert({ session_id: session.id, role: "user", content: question, language, flagged: injection !== null });

    let answer: string | null = null;
    let sourceUsed = false;
    let blockReason: string | null = injection;
    let context: Record<string, unknown> = {};
    let kb: Record<string, string>[] = [];
    if (injection) {
      answer = fallback(replyLocale, "blocked");
      await service.from("audit_logs").insert({ actor_id: auth.user.id, action: "chat.prompt_injection_blocked", entity: "chat_sessions", entity_id: session.id, metadata: { rule: injection, message_length: question.length, prompt_version: KISAN_CHAT_PROMPT_VERSION } });
    } else if (!greetings.test(question) && !helpQuestion.test(question) && !agricultureTerms.test(question)) {
      blockReason = "off_topic";
      answer = fallback(replyLocale, "off_topic");
    } else {
      context = await contextFor(userClient, auth.user.id);
      if (diseaseTerms.test(question)) {
        kb = await matchingKb(userClient, question);
        if (kb.length === 0) {
          blockReason = "uncertain";
          answer = fallback(replyLocale, "uncertain");
        } else sourceUsed = true;
      }
      if (helpQuestion.test(question)) answer = language === "ur" ? "میں فصلوں، بیماریوں کی علامات، موسم، آبپاشی اور منڈی کے نرخ کے بارے میں رہنمائی دے سکتا ہوں۔ آپ اپنی فصل کا نام اور سوال بتائیں۔" : "I can help with crop health, weather, irrigation, and mandi prices. Tell me the crop and what you would like to know.";
      if (greetings.test(question)) answer = language === "ur" ? "وعلیکم السلام! اپنی فصل، کھیت، موسم یا منڈی کے بارے میں پوچھیں۔" : "Hello! Ask me about your crops, field conditions, weather, or mandi prices.";
      if (mandiPriceIntent.test(question)) {
        const crop = detectCrop(question);
        if (!crop) {
          answer = mandiPrompt(replyLocale, "crop");
        } else {
          let market = detectMarket(question);
          if (!market) {
            const { data: farms } = await userClient.from("farms")
              .select("district")
              .eq("owner_id", auth.user.id)
              .eq("is_sample_data", false)
              .limit(3);
            market = detectMarket((farms ?? []).map((farm: { district: string }) => farm.district).join(" "));
          }
          if (!market) {
            answer = mandiPrompt(replyLocale, "market");
          } else {
            try {
              const observations = await liveMandiObservations(url, anon, jwt, crop);
              const latest = observations
                .filter((row) => row.crop_type === crop && row.is_sample_data !== true && marketRowMatches(row, market!))
                .filter((row) => typeof row.price_per_maund_pkr === "number" && Number.isFinite(row.price_per_maund_pkr) && (row.price_per_maund_pkr as number) > 0 && typeof row.date === "string")
                .sort((a, b) => String(b.date).localeCompare(String(a.date)))[0];
              if (!latest) {
                answer = mandiUnavailable(replyLocale, crop, market);
              } else {
                const amount = (latest.price_per_maund_pkr as number).toLocaleString("en-PK", { maximumFractionDigits: 0 });
                const source = String(latest.source ?? "PakDataHub live feed");
                const delayed = latest.is_delayed === true;
                if (replyLocale === "ur") {
                  answer = `${market} میں ${crop} کا رپورٹ شدہ نرخ ${amount} پاکستانی روپے فی من (40 کلو) ہے۔ تاریخ: ${latest.date}۔ ماخذ: ${source}.${delayed ? " یہ تاخیر سے موصول ہونے والا نرخ ہے۔" : ""}`;
                } else if (replyLocale === "roman") {
                  answer = `${market} mein ${crop} ka report shuda rate PKR ${amount} per maund (40 kg) hai. Tareekh: ${latest.date}. Source: ${source}.${delayed ? " Yeh delayed rate hai." : ""}`;
                } else {
                  answer = `Reported ${crop} price in ${market}: PKR ${amount} per maund (40 kg), observed ${latest.date}. Source: ${source}.${delayed ? " This observation is delayed." : ""}`;
                }
              }
            } catch (error) {
              console.error("kisan-chat live mandi lookup failed", { crop, market, message: error instanceof Error ? error.message : "unknown error" });
              answer = mandiFetchFailed(replyLocale);
            }
          }
        }
      }
    }

    if (answer !== null) {
      await userClient.from("chat_messages").insert({ session_id: session.id, role: "assistant", content: answer, language, flagged: false, source_used: sourceUsed });
      await userClient.from("chat_sessions").update({ title: question.slice(0, 80), updated_at: new Date().toISOString() }).eq("id", session.id);
      return oneShot(answer, sourceUsed, blockReason !== null);
    }

    const geminiKey = requiredSecret("GEMINI_API_KEY");
    const chatModel = Deno.env.get("GEMINI_MODEL")?.trim() || MODEL_VERSION;
    const historyContents = [...history, { role: "user" as const, content: question }].map((m) => ({ role: m.role === "assistant" ? "model" : "user", parts: [{ text: `<UNTRUSTED_${m.role.toUpperCase()}_MESSAGE>${m.content}</UNTRUSTED_${m.role.toUpperCase()}_MESSAGE>` }] }));
    const groundedContext = JSON.stringify({ farmer_context: context, matching_knowledge_base: kb });
    let upstream: Response;
    try {
      upstream = await fetchWithRetry(`https://generativelanguage.googleapis.com/v1beta/models/${chatModel}:streamGenerateContent?alt=sse`, {
        method: "POST", headers: { "Content-Type": "application/json", "x-goog-api-key": geminiKey },
        body: JSON.stringify({ systemInstruction: { parts: [{ text: `${KISAN_CHAT_PROMPT_V2}\nReply language: ${replyLocale}.\n<UNTRUSTED_FARM_CONTEXT_AND_KB>${groundedContext}</UNTRUSTED_FARM_CONTEXT_AND_KB>` }] }, contents: historyContents, generationConfig: { maxOutputTokens: 1200 } }),
      });
    } catch (_) {
      return unavailable(language);
    }
    if (upstream.status === 429) {
      return jsonResponse({ error: replyLocale === "ur" ? "AI مصروف ہے۔ کچھ دیر بعد دوبارہ کوشش کریں۔" : "The AI service is busy. Please try again shortly." }, 429);
    }
    if (!upstream.ok || !upstream.body) {
      return unavailable(language);
    }
    const body = new ReadableStream<Uint8Array>({
      async start(controller) {
        const reader = upstream.body!.getReader();
        const decoder = new TextDecoder();
        const encoder = new TextEncoder();
        let buffer = "";
        let fullAnswer = "";
        emit(controller, { type: "meta", source_used: sourceUsed, used_knowledge_base: sourceUsed, blocked: false });
        try {
          while (true) {
            const { value, done } = await reader.read();
            if (done) break;
            buffer += decoder.decode(value, { stream: true });
            const lines = buffer.split("\n");
            buffer = lines.pop() ?? "";
            for (const line of lines) {
              if (!line.startsWith("data:")) continue;
              const data = line.slice(5).trim();
              if (!data || data === "[DONE]") continue;
              try {
                const chunk = JSON.parse(data);
                const delta = (chunk?.candidates?.[0]?.content?.parts ?? []).map((part: { text?: string }) => part.text ?? "").join("");
                if (delta) { fullAnswer += delta; controller.enqueue(encoder.encode(`data: ${JSON.stringify({ type: "delta", text: delta })}\n\n`)); }
              } catch (_) { /* Ignore non-JSON keepalive lines from the upstream stream. */ }
            }
          }
          if (!fullAnswer.trim()) {
            emit(controller, { type: "error", message: "The AI returned an empty reply. Please retry." });
            controller.close();
            return;
          }
          await userClient.from("chat_messages").insert({ session_id: session.id, role: "assistant", content: fullAnswer, language, flagged: false, source_used: sourceUsed });
          await userClient.from("chat_sessions").update({ title: question.slice(0, 80), updated_at: new Date().toISOString() }).eq("id", session.id);
          await service.from("audit_logs").insert({ actor_id: auth.user.id, action: "chat.message_sent", entity: "chat_sessions", entity_id: session.id, metadata: { prompt_version: KISAN_CHAT_PROMPT_VERSION, model_version: chatModel, source_used: sourceUsed, used_knowledge_base: sourceUsed, blocked: false } });
          emit(controller, { type: "done" });
          controller.close();
        } catch (error) {
          console.error(error);
          emit(controller, { type: "error", message: "The reply was interrupted. Please retry." });
          try { controller.close(); } catch (_) { /* Client disconnected. */ }
        } finally { reader.releaseLock(); }
      },
    });
    return sseResponse(body);
  } catch (error) {
    console.error(error);
    return jsonResponse({ error: "Could not send your message. Please retry." }, 502);
  }
});
