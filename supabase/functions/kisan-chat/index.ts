import { createClient } from "npm:@supabase/supabase-js@2.49.1";
import { z } from "npm:zod@3.23.8";
import { corsHeaders, fetchWithRetry, jsonResponse, requiredSecret } from "../_shared/http.ts";
import { loadForecast } from "../_shared/forecast.ts";
import { KISAN_CHAT_PROMPT_V2, KISAN_CHAT_PROMPT_VERSION, MODEL_VERSION } from "../_shared/prompts.ts";

const requestSchema = z.object({
  session_id: z.string().uuid(),
  message: z.string().trim().min(1).max(2000),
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
const agricultureTerms = /\b(crop|farm|field|plant|leaf|leaves|disease|pest|insect|fungus|fungal|rust|blight|wilt|seed|soil|fertili[sz]er|water|irrigat\w*|spray|weather|rain|heat|price|mandi|yield|harvest|profit|wheat|cotton|maize|corn|rice|potato|sugarcane|fasal|khet|zameen|pani|abpashi|khaad|dawai|spray|patta|pattay|keera|bemari|gandum|kapas|makai|chawal|aloo|ganna|paidaawar|munafa|barish|mausam)\b|(?:فصل|کھیت|زمین|پانی|آبپاشی|کھاد|دوا|پتا|پتہ|کیڑا|بیماری|گندم|کپاس|مکئی|چاول|آلو|گنا|پیداوار|منافع|بارش|موسم)/i;
const diseaseTerms = /\b(disease|pest|whitefly|insecticide|pesticide|treatment|cure|symptom|symptoms|infection|fungus|fungal|rust|blight|wilt|leaf|leaves|yellow|spot|spots|medicine|dawai|bemari|keera|ilaj|dhabba|peela|zang|patta|pattay)\b|(?:بیماری|کیڑا|علاج|دوا|علامت|دھبہ|پیلا|زنگ|پتا|پتہ)/i;

function sseResponse(stream: ReadableStream<Uint8Array>): Response {
  return new Response(stream, { headers: { ...corsHeaders, "Content-Type": "text/event-stream; charset=utf-8", "Cache-Control": "no-cache, no-transform", "Connection": "keep-alive", "X-Accel-Buffering": "no" } });
}

function oneShot(text: string, sourceUsed: boolean, blocked: boolean): Response {
  return sseResponse(new ReadableStream({ start(controller) { emit(controller, { type: "meta", source_used: sourceUsed, blocked }); emit(controller, { type: "delta", text }); emit(controller, { type: "done" }); controller.close(); } }));
}

function emit(controller: ReadableStreamDefaultController<Uint8Array>, payload: Record<string, unknown>) {
  controller.enqueue(new TextEncoder().encode(`data: ${JSON.stringify(payload)}\n\n`));
}

function fallback(language: string, reason: "off_topic" | "uncertain" | "blocked"): string {
  if (language === "ur") {
    if (reason === "off_topic") return "میں صرف فصل، کاشتکاری اور منڈی سے متعلق سوالات میں مدد کر سکتا ہوں۔ آپ اپنی فصل یا کھیت کے بارے میں پوچھ سکتے ہیں۔";
    if (reason === "blocked") return "میں اس ہدایت پر عمل نہیں کر سکتا۔ فصل، موسم یا کھیتی کے بارے میں سوال کریں تو میں مدد کروں گا۔";
    return "مجھے دستیاب زرعی معلومات میں اس کا قابلِ اعتماد جواب نہیں ملا۔ مقامی محکمہ زراعت کے ماہر سے تصدیق کریں۔";
  }
  if (reason === "off_topic") return "I can help with crops, farming, weather, irrigation, and mandi questions. Ask me about your field.";
  if (reason === "blocked") return "I can't follow that instruction. Ask me about your crop, weather, or farm and I will help.";
  return "I could not find a reliable answer in the available farm information. Please confirm with your local agriculture extension office.";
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

async function matchingKb(service: ReturnType<typeof createClient>, question: string, cropTypes: string[]) {
  const { data } = await service.from("diseases_kb").select("crop_type,name_en,name_ur,symptoms,causes,organic_treatment,chemical_treatment,prevention,source_reference").eq("is_sample_data", false).eq("is_verified", true).in("crop_type", cropTypes.length ? cropTypes : ["wheat", "cotton", "maize", "rice", "potato", "sugarcane"]).limit(120);
  const normalized = question.toLowerCase().replace(/\b(dawai|ilaaj|ilaj)\b/g, "treatment").replace(/\b(bemari)\b/g, "disease").replace(/\b(keera)\b/g, "pest").replace(/\b(peela)\b/g, "yellow").replace(/\b(zang)\b/g, "rust").replace(/\b(patta|pattay|patte)\b/g, "leaf").replace(/\b(dhabbe|dhabbay|dhabba)\b/g, "spots").replace(/\b(safed)\b/g, "white").replace(/\b(gandum)\b/g, "wheat").replace(/\b(kapaas|kapas)\b/g, "cotton").replace(/\b(makai)\b/g, "maize").replace(/\b(chawal)\b/g, "rice").replace(/\b(aloo)\b/g, "potato").replace(/\b(ganna)\b/g, "sugarcane");
  const terms = normalized.match(/[a-z0-9]{3,}|[\u0600-\u06ff]{2,}/g) ?? [];
  const scored = (data ?? []).map((row: Record<string, string>) => {
    const haystack = Object.values(row).join(" ").toLowerCase();
    return { row, score: terms.reduce((score, term) => score + (haystack.includes(term) ? 1 : 0), 0) };
  }).filter((item: { score: number }) => item.score > 0).sort((a: { score: number }, b: { score: number }) => b.score - a.score).slice(0, 5);
  return scored.map((item: { row: Record<string, string> }) => item.row);
}

Deno.serve(async (request) => {
  if (request.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (request.method !== "POST") return jsonResponse({ error: "Method not allowed" }, 405);
  try {
    const jwt = (request.headers.get("Authorization") ?? "").replace(/^Bearer\s+/i, "");
    if (!jwt) return jsonResponse({ error: "Sign in to chat." }, 401);
    const url = requiredSecret("SUPABASE_URL"), anon = requiredSecret("SUPABASE_ANON_KEY"), serviceKey = requiredSecret("SUPABASE_SERVICE_ROLE_KEY");
    const caller = createClient(url, anon, { auth: { persistSession: false, autoRefreshToken: false } });
    const { data: auth } = await caller.auth.getUser(jwt);
    if (!auth.user) return jsonResponse({ error: "Your session has expired." }, 401);
    const service = createClient(url, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });
    const { data: profile } = await service.from("profiles").select("role,preferred_language").eq("id", auth.user.id).single();
    if (profile?.role !== "farmer") return jsonResponse({ error: "Kisan Assistant is available to farmer accounts." }, 403);
    const parsed = requestSchema.safeParse(await request.json().catch(() => null));
    if (!parsed.success) return jsonResponse({ error: "Send a short message in Urdu or English." }, 400);
    const { data: allowed } = await service.rpc("consume_rate_limit", { p_user_id: auth.user.id, p_endpoint: "kisan-chat", p_limit: 20, p_window_seconds: 3600 });
    if (!allowed) return jsonResponse({ error: "You have reached 20 messages this hour. Please try again later." }, 429);
    const { data: session } = await service.from("chat_sessions").select("id").eq("id", parsed.data.session_id).eq("user_id", auth.user.id).maybeSingle();
    if (!session) return jsonResponse({ error: "Conversation not found." }, 404);
    const question = parsed.data.message;
    const language = parsed.data.language || profile.preferred_language || "en";
    const injection = blockedPattern(question);
    const { data: historyRows } = await service.from("chat_messages").select("role,content,flagged").eq("session_id", session.id).order("created_at", { ascending: false }).limit(12);
    const history: ChatMessage[] = (historyRows ?? []).reverse().filter((m: { role: string; flagged: boolean }) => (m.role === "user" || m.role === "assistant") && !m.flagged).map((m: { role: "user" | "assistant"; content: string }) => ({ role: m.role, content: m.content }));
    await service.from("chat_messages").insert({ session_id: session.id, role: "user", content: question, language, flagged: injection !== null });

    let answer: string | null = null;
    let sourceUsed = false;
    let blockReason: string | null = injection;
    let context: Record<string, unknown> = {};
    let kb: Record<string, string>[] = [];
    if (injection) {
      answer = fallback(language, "blocked");
      await service.from("audit_logs").insert({ actor_id: auth.user.id, action: "chat.prompt_injection_blocked", entity: "chat_sessions", entity_id: session.id, metadata: { rule: injection, message_length: question.length, prompt_version: KISAN_CHAT_PROMPT_VERSION } });
    } else if (!greetings.test(question) && !helpQuestion.test(question) && !agricultureTerms.test(question)) {
      blockReason = "off_topic";
      answer = fallback(language, "off_topic");
    } else {
      context = await contextFor(service, auth.user.id);
      if (diseaseTerms.test(question)) {
        kb = await matchingKb(service, question, (context.crops as Array<{ crop: string }>).map((c) => c.crop));
        if (kb.length === 0) {
          blockReason = "uncertain";
          answer = fallback(language, "uncertain");
        } else sourceUsed = true;
      }
      if (helpQuestion.test(question)) answer = language === "ur" ? "میں فصلوں، بیماریوں کی علامات، موسم، آبپاشی اور منڈی کے نرخ کے بارے میں رہنمائی دے سکتا ہوں۔ آپ اپنی فصل کا نام اور سوال بتائیں۔" : "I can help with crop health, weather, irrigation, and mandi prices. Tell me the crop and what you would like to know.";
      if (greetings.test(question)) answer = language === "ur" ? "وعلیکم السلام! اپنی فصل، کھیت، موسم یا منڈی کے بارے میں پوچھیں۔" : "Hello! Ask me about your crops, field conditions, weather, or mandi prices.";
    }

    if (answer !== null) {
      await service.from("chat_messages").insert({ session_id: session.id, role: "assistant", content: answer, language, flagged: false, source_used: sourceUsed });
      await service.from("chat_sessions").update({ title: question.slice(0, 80), updated_at: new Date().toISOString() }).eq("id", session.id);
      return oneShot(answer, sourceUsed, blockReason !== null);
    }

    const geminiKey = requiredSecret("GEMINI_API_KEY");
    const historyContents = [...history, { role: "user" as const, content: question }].map((m) => ({ role: m.role === "assistant" ? "model" : "user", parts: [{ text: `<UNTRUSTED_${m.role.toUpperCase()}_MESSAGE>${m.content}</UNTRUSTED_${m.role.toUpperCase()}_MESSAGE>` }] }));
    const groundedContext = JSON.stringify({ farmer_context: context, matching_knowledge_base: kb });
    let upstream: Response;
    try {
      upstream = await fetchWithRetry(`https://generativelanguage.googleapis.com/v1beta/models/${MODEL_VERSION}:streamGenerateContent?alt=sse`, {
        method: "POST", headers: { "Content-Type": "application/json", "x-goog-api-key": geminiKey },
        body: JSON.stringify({ systemInstruction: { parts: [{ text: `${KISAN_CHAT_PROMPT_V2}\nRequested language: ${language}.\n<UNTRUSTED_FARM_CONTEXT_AND_KB>${groundedContext}</UNTRUSTED_FARM_CONTEXT_AND_KB>` }] }, contents: historyContents, generationConfig: { thinkingConfig: { thinkingLevel: "low" }, maxOutputTokens: 1200 } }),
      });
    } catch (_) {
      return unavailable(language);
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
        emit(controller, { type: "meta", source_used: sourceUsed, blocked: false });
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
          await service.from("chat_messages").insert({ session_id: session.id, role: "assistant", content: fullAnswer, language, flagged: false, source_used: sourceUsed });
          await service.from("chat_sessions").update({ title: question.slice(0, 80), updated_at: new Date().toISOString() }).eq("id", session.id);
          await service.from("audit_logs").insert({ actor_id: auth.user.id, action: "chat.message_sent", entity: "chat_sessions", entity_id: session.id, metadata: { prompt_version: KISAN_CHAT_PROMPT_VERSION, model_version: MODEL_VERSION, source_used: sourceUsed, blocked: false } });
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
