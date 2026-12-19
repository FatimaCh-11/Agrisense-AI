// Read-only adapter for the public market observations supplied by PakDataHub.
const crops: Record<string, string[]> = {
  wheat: ["wheat"],
  cotton: ["seed_cotton_phutti"],
  maize: ["maize"],
  rice: ["rice_basmati_super_new", "rice_basmati_385", "rice_irri",
    "rice_kainat_new", "rice_basmati_super_old", "rice_kainat_old"],
  potato: ["potato_fresh", "potato_store", "potato_sugar_free"],
  sugarcane: ["sugarcane"],
};
const markets: Record<string, [string, string]> = {
  sahiwal: ["Sahiwal", "Sahiwal"],
  okara: ["Okara", "Okara"],
  pakpattan: ["Pakpattan", "Pakpattan"],
  multan: ["Multan", "Multan"],
  chistian: ["Chishtian", "Bahawalnagar"],
};
const cache = new Map<string, { expires: number; rows: unknown[] }>();

Deno.serve(async (request) => {
  const headers = {
    "Access-Control-Allow-Origin": "*",
    "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info",
    "Access-Control-Allow-Methods": "POST, OPTIONS",
    "Content-Type": "application/json",
  };
  if (request.method === "OPTIONS") return new Response("ok", { headers });
  if (request.method !== "POST") return new Response(JSON.stringify({ error: "POST required" }), { status: 405, headers });
  try {
    const body = await request.json();
    const slugs = crops[body.crop];
    if (!slugs) return new Response(JSON.stringify({ error: "Unsupported crop" }), { status: 400, headers });
    const cached = cache.get(body.crop);
    if (cached && cached.expires > Date.now()) {
      return new Response(JSON.stringify({ rows: cached.rows }), { headers });
    }
    const key = Deno.env.get("PAKDATAHUB_API_KEY");
    if (!key) return new Response(JSON.stringify({ error: "Price feed unavailable" }), { status: 503, headers });
    const attempts = await Promise.allSettled(slugs.map(async (slug) => {
      const url = new URL("https://api.pakdatahub.com/v1/agri/latest");
      url.searchParams.set("commodity", slug);
      const response = await fetch(url, { headers: { "X-API-Key": key }, signal: AbortSignal.timeout(15000) });
      if (!response.ok) throw new Error("Price provider unavailable");
      const payload = await response.json();
      if (payload.success !== true || !Array.isArray(payload.data)) throw new Error("Invalid price response");
      return payload.data as Record<string, unknown>[];
    }));
    const results = attempts.flatMap((a) => a.status === "fulfilled" ? [a.value] : []);
    if (!results.length) throw new Error("Price provider unavailable");
    const seen = new Set<string>();
    const rows = results.flat().flatMap((item) => {
      const market = markets[String(item.market_slug)];
      const fqp = item.fqp;
      if (!market || item.province !== "Punjab" || item.unit !== "pkr_per_100kg" ||
          typeof fqp !== "number" || !Number.isFinite(fqp) || fqp <= 0 ||
          typeof item.date !== "string" || !/^\d{4}-\d{2}-\d{2}$/.test(item.date)) return [];
      const marketSlug = String(item.market_slug);
      if (seen.has(marketSlug)) return [];
      seen.add(marketSlug);
      return [{
        id: `pakdatahub:${item.market_slug}:${item.commodity_slug}:${item.date}`,
        crop_type: body.crop, mandi_name: market[0], district: market[1],
        price_per_maund_pkr: fqp * 0.4, date: item.date,
        source: `PakDataHub / AMIS Punjab · ${item.commodity}`,
        source_url: "https://pakdatahub.com/docs/data-agri-prices",
        original_unit: "PKR/100kg", is_sample_data: false,
        live_feed: true,
        is_delayed: Date.now() - Date.parse(item.date) > 2 * 86400000,
      }];
    });
    cache.set(body.crop, { expires: Date.now() + 15 * 60 * 1000, rows });
    return new Response(JSON.stringify({ rows }), { headers });
  } catch {
    return new Response(JSON.stringify({ error: "Price feed unavailable" }), { status: 503, headers });
  }
});
