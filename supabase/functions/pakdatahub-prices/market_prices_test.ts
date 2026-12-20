import { selectMarketPrices, withChishtianHistory, type PriceRow } from "./market_prices.ts";

function row(market: string, date: string, fqp = 5000): PriceRow {
  return { market_slug: market, date, fqp, province: "Punjab", unit: "pkr_per_100kg" };
}

Deno.test("selects the newest valid quote per market", () => {
  const selected = selectMarketPrices([
    row("chistian", "2026-12-05"), row("chistian", "2026-12-12", 5100),
    row("sahiwal", "2026-12-13", 0),
  ]);
  if (selected.length !== 1 || selected[0].fqp !== 5100) throw new Error("Unexpected quotes");
});

Deno.test("uses dated Chishtian history only when latest omits it", async () => {
  let calls = 0;
  const load = async () => { calls++; return [row("chistian", "2026-12-12", 5100)]; };
  const result = await withChishtianHistory([row("sahiwal", "2026-12-18")], ["potato_fresh"], load);
  if (calls !== 1 || result.length !== 2) throw new Error("Missing history");
  await withChishtianHistory([row("chistian", "2026-12-12")], ["potato_fresh"], load);
  if (calls !== 1) throw new Error("Unnecessary history request");
});

Deno.test("does not substitute another market when history fails", async () => {
  const result = await withChishtianHistory([row("okara", "2026-12-18")], ["wheat", "maize"],
    async (commodity) => {
      if (commodity === "wheat") throw new Error("Unavailable");
      return [row("multan", "2026-12-12")];
    });
  if (result.length !== 1 || result[0].market_slug !== "okara") throw new Error("Unexpected quote");
});
