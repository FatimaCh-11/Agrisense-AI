import { deepStrictEqual, equal } from "node:assert";
import { test } from "node:test";
import { matchKnowledge, replyLanguage, type KnowledgeEntry } from "./knowledge_match.ts";

const rows: KnowledgeEntry[] = [
  { crop_type: "wheat", name_en: "Yellow rust", name_ur: "زرد زنگ", symptoms: "Yellow stripes" },
  { crop_type: "wheat", name_en: "Brown rust", name_ur: "بھورا زنگ", symptoms: "Brown pustules" },
  { crop_type: "rice", name_en: "Rice blast", name_ur: "چاول کا جھلساؤ", symptoms: "Diamond lesions" },
];

test("matches Urdu disease names and crop", () => {
  equal(replyLanguage("گندم میں زرد زنگ کیا ہے؟", "en"), "ur");
  equal(matchKnowledge(rows, "گندم میں زرد زنگ کیا ہے؟")[0]?.name_en, "Yellow rust");
});

test("matches Roman Urdu crop and disease names", () => {
  equal(replyLanguage("Gandum mein zang kya hai?", "en"), "roman");
  equal(matchKnowledge(rows, "Gandum mein zang kya hai?").length, 2);
});

test("returns no entries for an uncovered disease", () => {
  deepStrictEqual(matchKnowledge(rows, "Describe potato zebra chip"), []);
});

test("limits results to three entries", () => {
  equal(matchKnowledge([...rows, ...rows], "wheat rust").length, 3);
});
