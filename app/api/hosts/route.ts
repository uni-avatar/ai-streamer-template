import { NextResponse } from "next/server";
import { fetchHosts } from "@/lib/platform";

export const dynamic = "force-dynamic";

/**
 * Server-side proxy for GET /v1/embed/hosts.
 * The browser never chooses the upstream URL and never sees the request leave
 * from its own origin with a different base URL.
 */
export async function GET() {
  const result = await fetchHosts();
  if (!result.ok) {
    return NextResponse.json(
      { error: result.code, message: result.message },
      { status: result.status },
    );
  }

  return NextResponse.json({ data: result.hosts });
}
