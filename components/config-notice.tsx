type ConfigNoticeProps = {
  missing: string[];
  invalid: string[];
};

export function ConfigNotice({ missing, invalid }: ConfigNoticeProps) {
  return (
    <section className="notice" role="alert">
      <div className="notice-mark" aria-hidden="true">
        !
      </div>
      <div className="notice-body">
        <h2>Finish setup to go live</h2>
        <p>
          This template needs one public embed key. The API and embed origins
          already default to production values.
        </p>

        {missing.length > 0 && (
          <ul className="notice-list">
            {missing.map((name) => (
              <li key={name}>
                <code>{name}</code> is not set
              </li>
            ))}
          </ul>
        )}

        {invalid.length > 0 && (
          <ul className="notice-list">
            {invalid.map((name) => (
              <li key={name}>
                <code>{name}</code> must be an http(s) origin, for example{" "}
                <code>https://api.dvideo.store</code>
              </li>
            ))}
          </ul>
        )}

        <p>Create an env file from the example and add the key:</p>
        <pre>
          <code>{`cp .env.example .env.local
# edit .env.local:
# NEXT_PUBLIC_EMBED_KEY=pk_live_...

npm run dev`}</code>
        </pre>
        <p className="notice-hint">
          Using Docker? Copy to <code>.env</code> instead, then run{" "}
          <code>docker compose up -d --build</code>. Restart the server after
          editing env values.
        </p>
      </div>
    </section>
  );
}
