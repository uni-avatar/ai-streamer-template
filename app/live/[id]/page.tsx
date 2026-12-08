import { CallRoom } from "@/components/call-room";
import { ConfigNotice } from "@/components/config-notice";
import { getConfig } from "@/lib/config";
import { fetchHosts } from "@/lib/platform";

export const dynamic = "force-dynamic";

type LivePageProps = {
  params: Promise<{ id: string }>;
};

export default async function LivePage({ params }: LivePageProps) {
  const { id: hostId } = await params;
  const config = getConfig();
  const embedKey = config.embedKey;

  if (!config.ready || !embedKey) {
    return (
      <main className="page">
        <ConfigNotice missing={config.missing} invalid={config.invalid} />
      </main>
    );
  }

  // Look up the display name. Failure is not fatal: the iframe is the actual
  // call, so render it with the host id as a fallback name.
  const result = await fetchHosts({ timeoutMs: 4000 });
  const host = result.ok
    ? result.hosts.find((item) => item.id === hostId)
    : undefined;

  const embedSrc = `${config.embedOrigin}/embed/h/${encodeURIComponent(
    hostId,
  )}?k=${encodeURIComponent(embedKey)}`;

  const platformNote = result.ok
    ? host
      ? undefined
      : "This host is not in the public list. The call page will show whether it is available."
    : `Host details are unavailable (${result.message}). You can still try the call.`;

  return (
    <CallRoom
      hostId={hostId}
      hostName={host?.name ?? hostId}
      embedSrc={embedSrc}
      embedOrigin={config.embedOrigin}
      platformNote={platformNote}
    />
  );
}
