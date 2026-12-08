-- PostgreSQL schema for the demo call log.
-- docker compose mounts this file into /docker-entrypoint-initdb.d/ and runs it
-- once, when the database cluster is first created.

CREATE TABLE IF NOT EXISTS visitors (
  id uuid PRIMARY KEY,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS call_events (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  visitor_id uuid NOT NULL REFERENCES visitors (id) ON DELETE CASCADE,
  host_id text NOT NULL,
  event text NOT NULL CHECK (event IN ('started', 'ended', 'error')),
  at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS call_events_visitor_at_idx
  ON call_events (visitor_id, at DESC);
