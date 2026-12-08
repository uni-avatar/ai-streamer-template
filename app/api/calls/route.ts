import { NextResponse } from "next/server";
import { getPool } from "@/lib/db";
import { ensureVisitorId, readVisitorId } from "@/lib/visitor";

export const dynamic = "force-dynamic";

const ALLOWED_EVENTS = new Set(["started", "ended", "error"]);

function databaseUnavailable() {
  return NextResponse.json(
    {
      error: "database_not_configured",
      message:
        "Set DATABASE_URL (and run db/init.sql) to record call history.",
    },
    { status: 503 },
  );
}

/** Last 20 call events for the visitor behind the httpOnly cookie. */
export async function GET() {
  const pool = getPool();
  if (!pool) return databaseUnavailable();

  const visitorId = await readVisitorId();
  if (!visitorId) return NextResponse.json({ data: [] });

  try {
    const { rows } = await pool.query<{
      id: string;
      host_id: string;
      event: string;
      at: Date;
    }>(
      `SELECT id, host_id, event, at
         FROM call_events
        WHERE visitor_id = $1
        ORDER BY at DESC, id DESC
        LIMIT 20`,
      [visitorId],
    );
    return NextResponse.json({ data: rows });
  } catch (error) {
    console.error("[api/calls] list failed", error);
    return NextResponse.json({ error: "database_error" }, { status: 500 });
  }
}

/** Body: { host_id: string, event: "started" | "ended" | "error" } */
export async function POST(request: Request) {
  const pool = getPool();
  if (!pool) return databaseUnavailable();

  let body: unknown;
  try {
    body = await request.json();
  } catch {
    return NextResponse.json({ error: "invalid_json" }, { status: 400 });
  }

  if (typeof body !== "object" || body === null) {
    return NextResponse.json({ error: "invalid_body" }, { status: 400 });
  }

  const record = body as Record<string, unknown>;
  const hostId =
    typeof record.host_id === "string" ? record.host_id.trim() : "";
  const event = typeof record.event === "string" ? record.event.trim() : "";

  if (!hostId || hostId.length > 128 || !ALLOWED_EVENTS.has(event)) {
    return NextResponse.json(
      {
        error: "invalid_body",
        message: "host_id is required; event must be started, ended or error.",
      },
      { status: 400 },
    );
  }

  const visitorId = await ensureVisitorId();

  try {
    await pool.query(
      "INSERT INTO visitors (id) VALUES ($1) ON CONFLICT (id) DO NOTHING",
      [visitorId],
    );
    const { rows } = await pool.query<{ id: string; at: Date }>(
      `INSERT INTO call_events (visitor_id, host_id, event)
       VALUES ($1, $2, $3)
       RETURNING id, at`,
      [visitorId, hostId, event],
    );
    return NextResponse.json(
      { ok: true, id: rows[0].id, at: rows[0].at },
      { status: 201 },
    );
  } catch (error) {
    console.error("[api/calls] insert failed", error);
    return NextResponse.json({ error: "database_error" }, { status: 500 });
  }
}
