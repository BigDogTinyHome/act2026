-- chargebyte CRM — Neon Postgres schema
-- Run once in your Neon SQL editor. Designed for use behind PostgREST (Neon Data API).

-- ============================================================================
-- Tables
-- ============================================================================

DROP TABLE IF EXISTS intel CASCADE;
DROP TABLE IF EXISTS agenda_slots CASCADE;
DROP TABLE IF EXISTS contacts CASCADE;
DROP TABLE IF EXISTS users CASCADE;

CREATE TABLE users (
  id          TEXT PRIMARY KEY,                          -- u1, u2, u3
  name        TEXT NOT NULL,
  initials    TEXT NOT NULL,
  color       TEXT NOT NULL,
  sort_order  INT  NOT NULL DEFAULT 0
);

-- Contacts are stored denormalized: people/notes/segments live as JSONB on the
-- contact row. Keeps the API surface tiny — read/write a contact = one request.
CREATE TABLE contacts (
  id                 TEXT PRIMARY KEY,                   -- c1, c2, ...
  company            TEXT NOT NULL,
  type               TEXT NOT NULL CHECK (type IN ('customer','prospect')),
  industry           TEXT NOT NULL DEFAULT '',
  website            TEXT NOT NULL DEFAULT '',
  booth              TEXT NOT NULL DEFAULT '',
  visited_our_booth  BOOLEAN NOT NULL DEFAULT false,
  meeting_complete   BOOLEAN NOT NULL DEFAULT false,
  last_discussed     TEXT NOT NULL DEFAULT '',
  segments           JSONB NOT NULL DEFAULT '[]'::jsonb,  -- ["EV"], ["EVSE"]
  assigned_to        JSONB NOT NULL DEFAULT '[]'::jsonb,  -- ["u1","u2"]
  people             JSONB NOT NULL DEFAULT '[]'::jsonb,  -- [{id,name,title,email,phone,cardImage}]
  notes              JSONB NOT NULL DEFAULT '[]'::jsonb,  -- [{id,date,contactIds,discussed,actions}]
  current_note       JSONB NOT NULL DEFAULT '{"contactIds":[],"discussed":"","actions":""}'::jsonb,
  sort_order         INT  NOT NULL DEFAULT 0,
  updated_at         TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_contacts_company ON contacts(company);
CREATE INDEX idx_contacts_type    ON contacts(type);
CREATE INDEX idx_contacts_booth   ON contacts(booth);

-- One row per agenda slot (meeting/social/event).
CREATE TABLE agenda_slots (
  id           TEXT PRIMARY KEY,                          -- "0::16:30::Welcome..."
  day_idx      INT  NOT NULL,
  day_label    TEXT NOT NULL,
  day_date     TEXT NOT NULL,
  time         TEXT NOT NULL,
  type         TEXT NOT NULL CHECK (type IN ('social','event','meeting')),
  company      TEXT NOT NULL,
  booth        TEXT NOT NULL DEFAULT '',
  descriptor   TEXT NOT NULL DEFAULT '',
  assigned_to  JSONB NOT NULL DEFAULT '[]'::jsonb,
  notes        TEXT NOT NULL DEFAULT '',
  sort_order   INT  NOT NULL DEFAULT 0
);

CREATE INDEX idx_agenda_day_time ON agenda_slots(day_idx, time);

-- One row per research bullet.
CREATE TABLE intel (
  id          SERIAL PRIMARY KEY,
  company     TEXT NOT NULL,                              -- matches contacts.company
  point       TEXT NOT NULL,
  url         TEXT NOT NULL DEFAULT '',
  sort_order  INT  NOT NULL DEFAULT 0,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_intel_company ON intel(company);

-- ============================================================================
-- Touch trigger to keep contacts.updated_at honest
-- ============================================================================
CREATE OR REPLACE FUNCTION touch_updated_at() RETURNS trigger AS $$
BEGIN NEW.updated_at = now(); RETURN NEW; END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS contacts_touch ON contacts;
CREATE TRIGGER contacts_touch BEFORE UPDATE ON contacts
  FOR EACH ROW EXECUTE FUNCTION touch_updated_at();

-- ============================================================================
-- PostgREST / Data API grants
-- The Neon Data API exposes tables to a configurable role. We grant SELECT/
-- INSERT/UPDATE/DELETE on the four tables to the `authenticated` role (the
-- role used when the bearer token is sent). The HTML PWA carries a long
-- random token in fetch headers — anyone without the token can't reach the
-- API. This is "shared password" level security; rotate the token if the
-- HTML leaks.
-- ============================================================================

-- Adjust these grants if your Neon project uses different role names.
GRANT USAGE ON SCHEMA public TO anon, authenticated;

GRANT SELECT, INSERT, UPDATE, DELETE ON users         TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON contacts      TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON agenda_slots  TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON intel         TO authenticated;
GRANT USAGE, SELECT ON SEQUENCE intel_id_seq          TO authenticated;
