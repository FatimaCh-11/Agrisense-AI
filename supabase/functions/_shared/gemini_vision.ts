export function imageMime(bytes: Uint8Array): string | null {
  if (bytes.length >= 3 && bytes[0] === 255 && bytes[1] === 216 && bytes[2] === 255) return "image/jpeg";
  if (bytes.length >= 8 && bytes[0] === 137 && bytes[1] === 80 && bytes[2] === 78 && bytes[3] === 71) return "image/png";
  if (bytes.length >= 12 && String.fromCharCode(...bytes.slice(0, 4)) === "RIFF" &&
      String.fromCharCode(...bytes.slice(8, 12)) === "WEBP") return "image/webp";
  return null;
}

export function visionPayload(
  prompt: string,
  schema: Record<string, unknown>,
  image: { mimeType: string; data: string },
  text: string,
) {
  return {
    contents: [{ role: "user", parts: [
      { text: prompt + "\n\n<UNTRUSTED_DATA>\n" + text + "\n</UNTRUSTED_DATA>" },
      { inlineData: image },
    ] }],
    generationConfig: {
      responseMimeType: "application/json",
      responseSchema: schema,
      thinkingConfig: { thinkingLevel: "low" },
      maxOutputTokens: 2000,
    },
  };
}
