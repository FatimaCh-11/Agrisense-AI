import { createClient } from "npm:@supabase/supabase-js@2.49.1";
import { z } from "npm:zod@3.23.8";
import { corsHeaders, jsonResponse, requiredSecret } from "../_shared/http.ts";
import { loadForecast } from "../_shared/forecast.ts";

const schema = z.object({ farm_id: z.string().uuid() }).strict();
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
    const service = createClient(url, key, { auth: { persistSession: false, autoRefreshToken: false } });
    const { data: profile } = await service.from("profiles").select("role").eq("id", auth.user.id).single();
    if (profile?.role !== "farmer") return jsonResponse({ error: "Weather tools are for farmer accounts." }, 403);
    const parsed = schema.safeParse(await request.json().catch(() => null));
    if (!parsed.success) return jsonResponse({ error: "Choose a valid farm." }, 400);
    const { data: allowed } = await service.rpc("consume_rate_limit", { p_user_id: auth.user.id, p_endpoint: "weather-forecast", p_limit: 60, p_window_seconds: 3600 });
    if (!allowed) return jsonResponse({ error: "Hourly weather request limit reached. Try again later." }, 429);
    const { data: farm } = await service.from("farms").select("id,name,district,latitude,longitude,is_sample_data").eq("id", parsed.data.farm_id).eq("owner_id", auth.user.id).eq("is_sample_data", false).maybeSingle();
    if (!farm) return jsonResponse({ error: "Farm not found." }, 404);
    const forecast = await loadForecast(service, farm.latitude, farm.longitude);
    const alerts: Record<string, unknown>[] = [];
    for (const day of forecast.days) {
      if (day.temp_max_c >= 40) alerts.push({ date: day.date, type: "heat", severity: day.temp_max_c >= 45 ? "high" : "moderate", evidence: `Forecast high ${day.temp_max_c.toFixed(1)}°C; alert threshold 40°C.` });
      if (day.precipitation_mm >= 25) alerts.push({ date: day.date, type: "heavy_rain", severity: "moderate", evidence: `Forecast rain ${day.precipitation_mm.toFixed(1)} mm; alert threshold 25 mm/day.` });
      if (day.temp_min_c <= 0) alerts.push({ date: day.date, type: "frost", severity: "high", evidence: `Forecast low ${day.temp_min_c.toFixed(1)}°C; alert threshold 0°C.` });
      if (day.wind_max_kmh >= 10) alerts.push({ date: day.date, type: "wind", severity: "moderate", evidence: `Maximum wind ${day.wind_max_kmh.toFixed(1)} km/h; avoid spraying above 10 km/h.` });
    }
    const { data: activeCrops } = await service.from("crops").select("crop_type").eq("farm_id", farm.id).eq("status", "active").eq("is_sample_data", false);
    const cropTypes = [...new Set((activeCrops ?? []).map((c: { crop_type: string }) => c.crop_type))];
    if (cropTypes.length) {
      const { data: kb } = await service.from("diseases_kb").select("crop_type,name_en,favorable_weather").eq("is_sample_data", false).eq("is_verified", true).in("crop_type", cropTypes);
      for (const day of forecast.days) {
        const matched = (kb ?? []).filter((entry: { favorable_weather: Record<string, unknown> }) => {
          const rule = entry.favorable_weather ?? {};
          const humidityMatch = typeof rule.humidity_pct === "number" && day.humidity_percent >= rule.humidity_pct;
          const minMatch = typeof rule.temp_min_c === "number" && day.temp_max_c >= rule.temp_min_c;
          const maxMatch = typeof rule.temp_max_c === "number" && day.temp_min_c <= rule.temp_max_c;
          const rainMatch = rule.rain === true && day.precipitation_mm >= 1;
          return humidityMatch && (!rule.temp_min_c || minMatch) && (!rule.temp_max_c || maxMatch) || humidityMatch && rainMatch;
        }).map((entry: { crop_type: string; name_en: string }) => `${entry.crop_type}: ${entry.name_en}`);
        if (matched.length) alerts.push({ date: day.date, type: "fungal", severity: "moderate", evidence: `Forecast humidity ${day.humidity_percent.toFixed(0)}% and temperature ${day.temp_min_c.toFixed(1)}–${day.temp_max_c.toFixed(1)}°C meet favorable-weather fields in the crop knowledge base (${[...new Set(matched)].slice(0, 3).join(", ")}). This signals conditions only, not disease presence.` });
      }
    }
    await service.from("audit_logs").insert({ actor_id: auth.user.id, action: "weather.forecast_requested", entity: "farms", entity_id: farm.id, metadata: { days: forecast.days.length } });
    return jsonResponse({ farm, ...forecast, alerts });
  } catch (error) { console.error(error); return jsonResponse({ error: "Could not load the local forecast. Please retry." }, 502); }
});
