export const markets: Record<string, [string, string]> = {
  sahiwal: ["Sahiwal", "Sahiwal"],
  okara: ["Okara", "Okara"],
  pakpattan: ["Pakpattan", "Pakpattan"],
  multan: ["Multan", "Multan"],
  chistian: ["Chishtian", "Bahawalnagar"],
};

export type PriceRow = Record<string, unknown>;

// Retain the newest valid observation for each market, including delayed ones.
export function selectMarketPrices(items: PriceRow[]): PriceRow[] {
  const valid = items.filter((item) =>
    Object.hasOwn(markets, String(item.market_slug)) && item.province === "Punjab" &&
    item.unit === "pkr_per_100kg" && typeof item.fqp === "number" &&
    Number.isFinite(item.fqp) && item.fqp > 0 && typeof item.date === "string" &&
    /^\d{4}-\d{2}-\d{2}$/.test(item.date) && Number.isFinite(Date.parse(item.date))
  );
  valid.sort((a, b) => String(b.date).localeCompare(String(a.date)));
  const seen = new Set<string>();
  return valid.filter((item) => {
    const slug = String(item.market_slug);
    if (seen.has(slug)) return false;
    seen.add(slug);
    return true;
  });
}

export async function withChishtianHistory(
  latest: PriceRow[],
  commodities: string[],
  loadHistory: (commodity: string) => Promise<PriceRow[]>,
): Promise<PriceRow[]> {
  if (selectMarketPrices(latest).some((row) => row.market_slug === "chistian")) {
    return selectMarketPrices(latest);
  }
  const history = await Promise.allSettled(commodities.map(loadHistory));
  const chishtian = history.flatMap((result) => result.status === "fulfilled" ? result.value : [])
    .filter((row) => row.market_slug === "chistian");
  return selectMarketPrices([...latest, ...chishtian]);
}
