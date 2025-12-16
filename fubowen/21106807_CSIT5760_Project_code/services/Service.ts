import { GoogleGenAI } from "@google/genai";

const getClient = () => {
  const apiKey = process.env.API_KEY;
  if (!apiKey) return null;
  return new GoogleGenAI({ apiKey });
};

export const generateMetadata = async (title: string, type: string) => {
  const ai = getClient();
  if (!ai) {
    // Fallback if no API key is provided
    return `[Mock AI] Generated metadata for ${title}. This simulates a legal description and copyright hash verification for a ${type} asset.`;
  }

  try {
    const response = await ai.models.generateContent({
      model: 'gemini-2.5-flash',
      contents: `Generate a professional, short legal copyright description (max 50 words) and 5 distinct keywords for a digital asset titled "${title}" of type "${type}". Return as JSON with keys "description" and "keywords".`,
      config: {
        responseMimeType: "application/json"
      }
    });
    return response.text;
  } catch (error) {
    console.error("Gemini API Error:", error);
    return JSON.stringify({
        description: `Auto-generated legal description for ${title}. Securely hashed on the blockchain.`,
        keywords: ["Copyright", "Blockchain", "DRM", type, "Secure"]
    });
  }
};