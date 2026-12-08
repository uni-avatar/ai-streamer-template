import { randomUUID } from "node:crypto";
import { cookies } from "next/headers";

const COOKIE_NAME = "visitor_id";
const COOKIE_MAX_AGE_SECONDS = 60 * 60 * 24 * 365;
const UUID_PATTERN =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;

export function isVisitorId(value: string | undefined): value is string {
  return Boolean(value && UUID_PATTERN.test(value));
}

/** Read-only lookup; safe to call from any route handler. */
export async function readVisitorId(): Promise<string | null> {
  const value = (await cookies()).get(COOKIE_NAME)?.value;
  return isVisitorId(value) ? value : null;
}

/**
 * Returns the visitor id, creating and persisting an httpOnly cookie when
 * needed. Only call this from a Route Handler or Server Action, where Next.js
 * allows cookies to be written.
 */
export async function ensureVisitorId(): Promise<string> {
  const jar = await cookies();
  const existing = jar.get(COOKIE_NAME)?.value;
  if (isVisitorId(existing)) return existing;

  const visitorId = randomUUID();
  jar.set(COOKIE_NAME, visitorId, {
    httpOnly: true,
    sameSite: "lax",
    secure: process.env.NODE_ENV === "production",
    path: "/",
    maxAge: COOKIE_MAX_AGE_SECONDS,
  });
  return visitorId;
}
