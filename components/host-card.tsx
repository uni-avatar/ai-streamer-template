import Link from "next/link";
import { HostCover } from "@/components/host-cover";
import type { EmbedHost } from "@/lib/platform";

function statusLabel(status: string): string {
  if (status === "online") return "Online";
  if (status === "busy") return "Busy";
  if (!status || status === "unknown") return "Unknown";
  return status.charAt(0).toUpperCase() + status.slice(1);
}

export function HostCard({ host }: { host: EmbedHost }) {
  const isOnline = host.status === "online";

  return (
    <Link
      href={`/live/${encodeURIComponent(host.id)}`}
      className="host-card"
      aria-label={`Open live call with ${host.name} (${statusLabel(host.status)})`}
    >
      <div className="cover-wrap">
        <HostCover src={host.cover_url} name={host.name} />
        <span className={`status-badge ${isOnline ? "is-online" : "is-busy"}`}>
          <span className="status-dot" />
          {statusLabel(host.status)}
        </span>
      </div>
      <div className="host-body">
        <h2>{host.name}</h2>
        <p>{host.language}</p>
      </div>
    </Link>
  );
}
