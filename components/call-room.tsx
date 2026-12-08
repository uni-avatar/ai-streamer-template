"use client";

import Link from "next/link";
import { useEffect, useRef, useState } from "react";

type CallRoomProps = {
  hostId: string;
  hostName: string;
  embedSrc: string;
  embedOrigin: string;
  platformNote?: string;
};

type Phase = "connecting" | "live" | "ended" | "error";

type CallStatus = {
  phase: Phase;
  message?: string;
};

const PHASE_LABEL: Record<Phase, string> = {
  connecting: "Connecting",
  live: "Live",
  ended: "Call ended",
  error: "Call error",
};

function eventType(data: unknown): string | null {
  if (typeof data === "string") return data;
  if (typeof data === "object" && data !== null) {
    const record = data as Record<string, unknown>;
    const type = record.type ?? record.event;
    if (typeof type === "string") return type;
  }
  return null;
}

function errorMessage(data: unknown): string | undefined {
  if (typeof data !== "object" || data === null) return undefined;
  const record = data as Record<string, unknown>;
  for (const candidate of [record.message, record.error, record.reason]) {
    if (typeof candidate === "string" && candidate.trim()) {
      return candidate.trim();
    }
  }
  const nested = record.data;
  if (typeof nested === "object" && nested !== null) {
    const message = (nested as Record<string, unknown>).message;
    if (typeof message === "string" && message.trim()) return message.trim();
  }
  return undefined;
}

/**
 * Hosts the platform call page in an iframe and mirrors its lifecycle events
 * into the local demo call log.
 */
export function CallRoom({
  hostId,
  hostName,
  embedSrc,
  embedOrigin,
  platformNote,
}: CallRoomProps) {
  const [status, setStatus] = useState<CallStatus>({ phase: "connecting" });
  const startedRef = useRef(false);
  const finishedRef = useRef(false);

  useEffect(() => {
    function record(event: "started" | "ended" | "error") {
      void fetch("/api/calls", {
        method: "POST",
        headers: { "content-type": "application/json" },
        body: JSON.stringify({ host_id: hostId, event }),
        keepalive: true,
      }).catch(() => {
        // Logging must never break the call itself.
      });
    }

    function onMessage(event: MessageEvent) {
      if (event.origin !== embedOrigin) return;

      const type = eventType(event.data);
      if (type === "dh:started") {
        setStatus({ phase: "live" });
        if (!startedRef.current) {
          startedRef.current = true;
          record("started");
        }
        return;
      }

      if (type === "dh:ended") {
        setStatus({ phase: "ended" });
        if (!finishedRef.current) {
          finishedRef.current = true;
          record("ended");
        }
        return;
      }

      if (type === "dh:error") {
        setStatus({ phase: "error", message: errorMessage(event.data) });
        if (!finishedRef.current) {
          finishedRef.current = true;
          record("error");
        }
      }
    }

    window.addEventListener("message", onMessage);
    return () => window.removeEventListener("message", onMessage);
  }, [embedOrigin, hostId]);

  return (
    <main className="call-page">
      <div className="call-topbar">
        <Link href="/" className="back-link">
          <span aria-hidden="true">←</span> All hosts
        </Link>
        <span
          className={`call-status is-${status.phase}`}
          role="status"
          aria-live="polite"
        >
          <span className="status-dot" />
          {PHASE_LABEL[status.phase]}
        </span>
      </div>

      <div className="call-heading">
        <div>
          <p className="eyebrow">Live call</p>
          <h1>{hostName}</h1>
        </div>
        <p className="call-hint">
          The embedded player asks for microphone access when the call starts.
        </p>
      </div>

      {platformNote && <p className="inline-warning">{platformNote}</p>}

      <div className="call-frame-wrap">
        <iframe
          className="call-frame"
          src={embedSrc}
          title={`Live call with ${hostName}`}
          allow="microphone; autoplay; fullscreen"
          allowFullScreen
        />
      </div>

      {status.phase === "error" && (
        <p className="call-error" role="alert">
          {status.message ?? "The call could not be started. Please try again."}
        </p>
      )}
    </main>
  );
}
