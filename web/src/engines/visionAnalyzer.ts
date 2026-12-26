import { EQUIPMENT } from '@/data/catalog';

const GEMINI_KEY_STORAGE = 'demirfit_gemini_key';

export function getStoredGeminiKey(): string {
  try {
    return localStorage.getItem(GEMINI_KEY_STORAGE) ?? '';
  } catch {
    return '';
  }
}

export function setStoredGeminiKey(key: string): void {
  try {
    if (key.trim()) localStorage.setItem(GEMINI_KEY_STORAGE, key.trim());
    else localStorage.removeItem(GEMINI_KEY_STORAGE);
  } catch {
    // Ignore storage errors
  }
}

export interface VisionMachineResult {
  equipmentId: string;
  detectedNameTR: string;
  brandGuess: string;
  setupTipTR: string;
  confidence: number;
}

function fileToBase64(file: File): Promise<{ base64: string; mimeType: string }> {
  return new Promise((resolve, reject) => {
    const reader = new FileReader();
    reader.onload = () => {
      const res = String(reader.result);
      const comma = res.indexOf(',');
      resolve({
        base64: comma >= 0 ? res.slice(comma + 1) : res,
        mimeType: file.type || 'image/jpeg',
      });
    };
    reader.onerror = () => reject(new Error('Fotoğraf okunamadı.'));
    reader.readAsDataURL(file);
  });
}

export async function analyzeMachinePhotoWithGemini(
  file: File,
  apiKey: string,
): Promise<VisionMachineResult> {
  const cleanKey = apiKey.trim();
  if (!cleanKey) {
    throw new Error('Gemini API anahtarı gerekli. Aşağıdan manuel seçim de yapabilirsin.');
  }

  const { base64, mimeType } = await fileToBase64(file);
  const catalogList = EQUIPMENT.map((e) => `${e.id}: ${e.name} (${e.englishName})`).join('\n');

  const prompt = `Sen bir spor salonu ekipman uzmanısın. Bu fotoğraftaki ana fitness aletini veya ekipmanını tespit et ve aşağıdaki katalogdan EN UYGUN Tek bir equipmentId seç:
${catalogList}

Sadece şu JSON formatında yanıt ver:
{"equipmentId":"...","detectedNameTR":"...","brandGuess":"...","setupTipTR":"Koltuk/pim/tutuş için 1 kısa pratik Türkçe ipucu","confidence":0.9}`;

  const url = `https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=${encodeURIComponent(cleanKey)}`;
  const res = await fetch(url, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      contents: [
        {
          parts: [
            { text: prompt },
            { inline_data: { mime_type: mimeType, data: base64 } },
          ],
        },
      ],
      generationConfig: {
        temperature: 0.2,
        responseMimeType: 'application/json',
      },
    }),
  });

  if (!res.ok) {
    throw new Error(`Görsel analiz servisi hata verdi (${res.status}). API anahtarını kontrol et.`);
  }

  const json = (await res.json()) as {
    candidates?: Array<{ content?: { parts?: Array<{ text?: string }> } }>;
  };
  const rawText = json.candidates?.[0]?.content?.parts?.[0]?.text ?? '';
  const parsed = JSON.parse(rawText) as VisionMachineResult;

  const valid = EQUIPMENT.some((e) => e.id === parsed.equipmentId);
  if (!valid) {
    throw new Error('Fotoğraftaki alet katalogla kesin eşleştirilemedi; aşağıdan manuel seçebilirsin.');
  }
  return parsed;
}
