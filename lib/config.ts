const DEFAULT_API_ORIGIN = "https://api.dvideo.store";
const DEFAULT_EMBED_ORIGIN = "https://anivo.live";

// Bracket access keeps env values dynamic at runtime. With dot access Next.js
// inlines NEXT_PUBLIC_* at build time, which would bake one key into the image.
function readEnv(name: string): string | undefined {
  const value = process.env[name];
  if (!value) return undefined;
  const trimmed = value.trim();
  return trimmed.length > 0 ? trimmed : undefined;
}

function normalizeOrigin(value: string | undefined, fallback: string): string | null {
  if (!value) return fallback;
  try {
    const url = new URL(value);
    if (url.protocol !== "https:" && url.protocol !== "http:") return null;
    return url.origin;
  } catch {
    return null;
  }
}

export type AppConfig = {
  embedKey?: string;
  apiOrigin: string;
  embedOrigin: string;
  ready: boolean;
  missing: string[];
  invalid: string[];
};

export function getConfig(): AppConfig {
  const embedKey = readEnv("NEXT_PUBLIC_EMBED_KEY");
  const apiOrigin = normalizeOrigin(readEnv("NEXT_PUBLIC_API_ORIGIN"), DEFAULT_API_ORIGIN);
  const embedOrigin = normalizeOrigin(readEnv("NEXT_PUBLIC_EMBED_ORIGIN"), DEFAULT_EMBED_ORIGIN);

  const missing = embedKey ? [] : ["NEXT_PUBLIC_EMBED_KEY"];
  const invalid = [
    ...(apiOrigin ? [] : ["NEXT_PUBLIC_API_ORIGIN"]),
    ...(embedOrigin ? [] : ["NEXT_PUBLIC_EMBED_ORIGIN"]),
  ];

  return {
    embedKey,
    apiOrigin: apiOrigin ?? DEFAULT_API_ORIGIN,
    embedOrigin: embedOrigin ?? DEFAULT_EMBED_ORIGIN,
    ready: missing.length === 0 && invalid.length === 0,
    missing,
    invalid,
  };
}
