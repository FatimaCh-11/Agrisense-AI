import { encodeBase64 } from "./http.ts";
import { imageMime, visionPayload } from "./gemini_vision.ts";

Deno.test("real leaf photo is included byte-for-byte in structured vision requests", async () => {
  const bytes = await Deno.readFile(new URL("../../../test/fixtures/wheat_leaf.jpg", import.meta.url));
  const mimeType = imageMime(bytes);
  if (mimeType !== "image/jpeg") throw new Error("Expected JPEG fixture");
  const schema = { type: "OBJECT" };
  const payload = visionPayload("Assess visible symptoms", schema, {
    mimeType, data: encodeBase64(bytes),
  }, "Selected crop: wheat");
  const part = payload.contents[0].parts[1];
  if (!part.inlineData) throw new Error("Missing inline image");
  const decoded = atob(part.inlineData.data);
  if (decoded.length !== bytes.length ||
      !bytes.every((byte, index) => byte === decoded.charCodeAt(index))) {
    throw new Error("Image bytes differ");
  }
  if (payload.generationConfig.responseMimeType !== "application/json" ||
      payload.generationConfig.responseSchema !== schema) throw new Error("Missing response schema");
});

Deno.test("unrecognized image data is rejected", () => {
  if (imageMime(new Uint8Array([1, 2, 3])) !== null) throw new Error("Unexpected image type");
});
