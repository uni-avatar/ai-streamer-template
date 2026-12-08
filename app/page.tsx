import { ConfigNotice } from "@/components/config-notice";
import { HostCard } from "@/components/host-card";
import { RecentCalls } from "@/components/recent-calls";
import { getConfig } from "@/lib/config";
import { fetchHosts } from "@/lib/platform";

export const dynamic = "force-dynamic";

function Hero() {
  return (
    <section className="hero">
      <p className="eyebrow">Real-time AI companions</p>
      <h1>
        Talk to an AI host,
        <br />
        live in your browser.
      </h1>
      <p className="lede">
        Pick a host below and start a real-time voice call inside the embedded
        player. Built with Next.js, the uni-avatar embed API, and PostgreSQL for
        a small demo call log.
      </p>
    </section>
  );
}

export default async function HomePage() {
  const config = getConfig();

  if (!config.ready) {
    return (
      <main className="page">
        <Hero />
        <ConfigNotice missing={config.missing} invalid={config.invalid} />
      </main>
    );
  }

  const result = await fetchHosts();

  return (
    <main className="page">
      <Hero />

      {result.ok ? (
        <section className="hosts-section" aria-labelledby="hosts-title">
          <div className="section-head">
            <h2 id="hosts-title">AI hosts</h2>
            <span className="section-meta">
              {result.hosts.length}{" "}
              {result.hosts.length === 1 ? "host" : "hosts"} online or busy
            </span>
          </div>

          {result.hosts.length === 0 ? (
            <p className="empty">
              No hosts are published for this embed key yet. Add one in the
              platform console, then reload.
            </p>
          ) : (
            <div className="host-grid">
              {result.hosts.map((host) => (
                <HostCard key={host.id} host={host} />
              ))}
            </div>
          )}
        </section>
      ) : (
        <section className="notice" role="alert">
          <div className="notice-mark" aria-hidden="true">
            !
          </div>
          <div className="notice-body">
            <h2>Could not load hosts</h2>
            <p>{result.message}</p>
            <ul className="notice-list">
              <li>
                Error code: <code>{result.code}</code>
              </li>
              <li>
                API origin: <code>{config.apiOrigin}</code>
              </li>
            </ul>
            <p className="notice-hint">
              Check <code>NEXT_PUBLIC_EMBED_KEY</code> and{" "}
              <code>NEXT_PUBLIC_API_ORIGIN</code>, then reload. See the
              troubleshooting section in README.md.
            </p>
          </div>
        </section>
      )}

      <RecentCalls />
    </main>
  );
}
