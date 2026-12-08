import { getConfig } from "@/lib/config";

const DEFAULT_TIMEOUT_MS = 8000;

export type EmbedHost = {
  id: string;
  name: string;
  language: string;
  status: string;
  cover_url: string | null;
};

export type HostsResult =
  | { ok: true; hosts: EmbedHost[] }
  | {
      ok: false;
      code:
        | "missing_embed_key"
        | "invalid_embed_key"
        | "platform_unreachable"
        | "platform_error"
        | "invalid_response";
      message: string;
      status: number;
    };

function isRecord(value: unknown): value is Record<string, unknown> {
  return typeof value === "object" && value !== null;
}

// cover_url may be relative ("/uploads/a.jpg") or absolute; make it safe to use
// in an <img> tag.
export function resolveAssetUrl(value: unknown, base: string): string | null {
  if (typeof value !== "string") return null;
  const trimmed = value.trim();
  if (!trimmed) return null;
  try {
    const url = new URL(trimmed, base);
    if (url.protocol !== "http:" && url.protocol !== "https:") return null;
    return url.toString();
  } catch {
    return null;
  }
}

/**
 * Server-only call to the platform embed API. The key never leaves the server
 * except inside the iframe URL that the platform expects to receive.
 */
export async function fetchHosts(
  options: { timeoutMs?: number } = {},
): Promise<HostsResult> {
  const config = getConfig();
  if (!config.embedKey) {
    return {
      ok: false,
      code: "missing_embed_key",
      message: "NEXT_PUBLIC_EMBED_KEY is not set.",
      status: 500,
    };
  }

  const endpoint = new URL("/v1/embed/hosts", config.apiOrigin);
  endpoint.searchParams.set("k", config.embedKey);

  let response: Response;
  try {
    response = await fetch(endpoint, {
      cache: "no-store",
      headers: { accept: "application/json" },
      signal: AbortSignal.timeout(options.timeoutMs ?? DEFAULT_TIMEOUT_MS),
    });
  } catch (error) {
    const detail = error instanceof Error ? error.message : "network error";
    return {
      ok: false,
      code: "platform_unreachable",
      message: `Could not reach ${config.apiOrigin}: ${detail}`,
      status: 502,
    };
  }

  if (response.status === 401 || response.status === 403) {
    return {
      ok: false,
      code: "invalid_embed_key",
      message: "The platform rejected the embed key. Check NEXT_PUBLIC_EMBED_KEY.",
      status: 401,
    };
  }

  if (!response.ok) {
    return {
      ok: false,
      code: "platform_error",
      message: `Platform returned HTTP ${response.status}.`,
      status: 502,
    };
  }

  let payload: unknown;
  try {
    payload = await response.json();
  } catch {
    return {
      ok: false,
      code: "invalid_response",
      message: "Platform returned a non-JSON response.",
      status: 502,
    };
  }

  if (!isRecord(payload) || !Array.isArray(payload.data)) {
    return {
      ok: false,
      code: "invalid_response",
      message: "Platform response did not contain a data array.",
      status: 502,
    };
  }

  const hosts: EmbedHost[] = [];
  for (const entry of payload.data) {
    if (!isRecord(entry)) continue;
    const id =
      typeof entry.id === "string"
        ? entry.id.trim()
        : typeof entry.id === "number"
          ? String(entry.id)
          : "";
    if (!id) continue;

    hosts.push({
      id,
      name:
        typeof entry.name === "string" && entry.name.trim()
          ? entry.name.trim()
          : id,
      language:
        typeof entry.language === "string" && entry.language.trim()
          ? entry.language.trim()
          : "Multilingual",
      status:
        typeof entry.status === "string" && entry.status.trim()
          ? entry.status.trim().toLowerCase()
          : "unknown",
      cover_url: resolveAssetUrl(entry.cover_url, config.apiOrigin),
    });
  }

  return { ok: true, hosts };
}
