export type KnowledgeEntry = {
  crop_type: string;
  name_en: string;
  name_ur: string;
  symptoms: string;
  [key: string]: unknown;
};

const aliases: Record<string, string> = {
  gandum: "wheat", kapas: "cotton", kapaas: "cotton", makai: "maize",
  chawal: "rice", aloo: "potato", ganna: "sugarcane", zang: "rust",
  "گندم": "wheat", "کپاس": "cotton", "مکئی": "maize",
  "چاول": "rice", "آلو": "potato", "گنا": "sugarcane",
};
const crops = new Set(["wheat", "cotton", "maize", "rice", "potato", "sugarcane"]);
const common = new Set([
  ...crops, "disease", "pest", "leaf", "leaves", "crop", "treatment", "what",
  "which", "with", "this", "have", "from", "yellow", "بیماری", "فصل", "پتے",
]);

function words(text: string): string[] {
  return (text.toLowerCase().match(/[a-z0-9]+|[\u0600-\u06ff]+/g) ?? [])
    .map((word) => aliases[word] ?? word);
}

export function matchKnowledge(rows: KnowledgeEntry[], question: string): KnowledgeEntry[] {
  const query = new Set(words(question));
  const namedCrops = [...query].filter((word) => crops.has(word));
  return rows.map((row) => {
    if (namedCrops.length && !namedCrops.includes(row.crop_type)) return { row, score: 0 };
    const names = words(row.name_en + " " + row.name_ur).filter((word) => !common.has(word));
    const symptoms = new Set(words(row.symptoms ?? "").filter((word) => !common.has(word)));
    const nameMatches = names.filter((word) => query.has(word)).length;
    const symptomMatches = [...symptoms].filter((word) => query.has(word)).length;
    return { row, score: nameMatches * 5 + Math.min(symptomMatches, 3) };
  }).filter((item) => item.score > 0)
    .sort((a, b) => b.score - a.score)
    .slice(0, 3).map((item) => item.row);
}

export function replyLanguage(question: string, preferred: string): "ur" | "roman" | "en" {
  if (/[\u0600-\u06ff]/.test(question)) return "ur";
  if (/\b(hai|hain|kya|kab|kaise|kyun|meri|mere|gandum|kapas|kapaas|makai|chawal|bemari|pani|barish|mausam|dawai|ilaj)\b/i.test(question)) return "roman";
  return preferred === "ur" && !/[a-z]/i.test(question) ? "ur" : "en";
}
