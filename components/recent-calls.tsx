"use client";

import { useEffect, useState } from "react";

type CallEvent = {
  id: string;
  host_id: string;
  event: string;
  at: string;
};

type State =
  | { kind: "loading" }
  | { kind: "ready"; events: CallEvent[] }
  | { kind: "disabled" }
  | { kind: "error" };

function formatWhen(value: string): string {
  const date = new Date(value);
  if (Number.isNaN(date.getTime())) return value;
  return date.toLocaleString(undefined, {
    month: "short",
    day: "numeric",
    hour: "2-digit",
    minute: "2-digit",
  });
}

function eventLabel(event: string): string {
  if (event === "started") return "Call started";
  if (event === "ended") return "Call ended";
  if (event === "error") return "Call error";
  return event;
}

export function RecentCalls() {
  const [state, setState] = useState<State>({ kind: "loading" });

  useEffect(() => {
    let cancelled = false;

    fetch("/api/calls", { cache: "no-store" })
      .then(async (response) => {
        if (response.status === 503) {
          if (!cancelled) setState({ kind: "disabled" });
          return;
        }
        if (!response.ok) throw new Error(`HTTP ${response.status}`);
        const payload: unknown = await response.json();
        const data =
          typeof payload === "object" && payload !== null
            ? (payload as { data?: unknown }).data
            : undefined;
        const events = Array.isArray(data) ? (data as CallEvent[]) : [];
        if (!cancelled) setState({ kind: "ready", events });
      })
      .catch(() => {
        if (!cancelled) setState({ kind: "error" });
      });

    return () => {
      cancelled = true;
    };
  }, []);

  return (
    <section className="history-section" aria-labelledby="history-title">
      <div className="section-head">
        <h2 id="history-title">Your recent calls</h2>
        <span className="section-meta">Last 20 events on this browser</span>
      </div>

      {state.kind === "loading" && (
        <div className="history-skeleton" aria-hidden="true">
          <span />
          <span />
          <span />
        </div>
      )}

      {state.kind === "disabled" && (
        <p className="empty">
          Call logging is off. Set <code>DATABASE_URL</code> and run{" "}
          <code>db/init.sql</code> to see your call history here.
        </p>
      )}

      {state.kind === "error" && (
        <p className="empty">
          Could not load call history. Check the server logs and the database
          connection.
        </p>
      )}

      {state.kind === "ready" && state.events.length === 0 && (
        <p className="empty">
          No calls yet. Pick a host above; started and ended events will appear
          here.
        </p>
      )}

      {state.kind === "ready" && state.events.length > 0 && (
        <ul className="history">
          {state.events.map((item) => (
            <li key={item.id}>
              <span
                className={`event-dot event-${item.event}`}
                aria-hidden="true"
              />
              <span className="history-main">
                <strong>{eventLabel(item.event)}</strong>
                <span>
                  Host <code>{item.host_id}</code>
                </span>
              </span>
              <time dateTime={item.at}>{formatWhen(item.at)}</time>
            </li>
          ))}
        </ul>
      )}
    </section>
  );
}
