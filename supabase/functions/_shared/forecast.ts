import { createClient } from "npm:@supabase/supabase-js@2.49.1";
import { fetchWithRetry } from "./http.ts";

export type ForecastDay = { date: string; temp_max_c: number; temp_min_c: number; precipitation_mm: number; humidity_percent: number; et0_mm: number; wind_max_kmh: number };

export async function loadForecast(service: ReturnType<typeof createClient>, latitude: number, longitude: number): Promise<{ days: ForecastDay[]; fetched_at: string }> {
  const key = `forecast:${latitude.toFixed(2)},${longitude.toFixed(2)}`;
  const cached = await service.from("weather_cache").select("data,fetched_at").eq("lat_lng_key", key).maybeSingle();
  if (cached.data && Date.now() - new Date(cached.data.fetched_at).getTime() < 3 * 60 * 60 * 1000) return cached.data.data;
  const params = new URLSearchParams({ latitude: String(latitude), longitude: String(longitude), daily: "temperature_2m_max,temperature_2m_min,precipitation_sum,et0_fao_evapotranspiration,wind_speed_10m_max", hourly: "relative_humidity_2m", forecast_days: "7", timezone: "Asia/Karachi" });
  const response = await fetchWithRetry(`https://api.open-meteo.com/v1/forecast?${params}`, { method: "GET" });
  if (!response.ok) throw new Error("Weather service unavailable");
  const raw = await response.json();
  const humidity: number[] = raw.hourly?.relative_humidity_2m ?? [];
  const humidityTimes: string[] = raw.hourly?.time ?? [];
  const daily = raw.daily;
  const days: ForecastDay[] = (daily?.time ?? []).map((date: string, i: number) => {
    const values = humidity.filter((_: number, j: number) => humidityTimes[j]?.startsWith(date));
    return { date, temp_max_c: daily.temperature_2m_max[i], temp_min_c: daily.temperature_2m_min[i], precipitation_mm: daily.precipitation_sum[i] ?? 0, humidity_percent: values.length ? values.reduce((a: number, b: number) => a + b, 0) / values.length : 0, et0_mm: daily.et0_fao_evapotranspiration[i] ?? 0, wind_max_kmh: daily.wind_speed_10m_max[i] ?? 0 };
  });
  const result = { days, fetched_at: new Date().toISOString() };
  await service.from("weather_cache").upsert({ lat_lng_key: key, data: result, fetched_at: result.fetched_at }, { onConflict: "lat_lng_key" });
  return result;
}
