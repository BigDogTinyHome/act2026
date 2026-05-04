# chargebyte CRM — Neon backend setup

The PWA can run two ways:

1. **Local-only** (default if `NEON_API_URL` is empty in `chargebyte-pwa.html`). Data lives in the HTML file. Edits are not persisted across team members.
2. **Neon-backed** (this guide). Data lives in a Postgres database hosted on Neon, accessed by the PWA over HTTPS via Neon's Data API (PostgREST). All three team members see the same data.

This is "shared password" security: the bearer token is baked into the HTML. Don't put the HTML on a public URL. Host it somewhere private (Vercel/Netlify with password protection, SharePoint, or pass it around as a file). Rotate the token if the file leaks.

---

## Prerequisites

- A Neon account: https://neon.tech (free tier is fine).
- 5 minutes.

## Step 1 — Create the Neon project

1. Sign in to Neon and create a new project. Pick a region close to Las Vegas (e.g., AWS US-West-2).
2. Name it something like `chargebyte-crm`.
3. Open the **SQL Editor** for the default branch.

## Step 2 — Run the schema

Open `schema.sql` from this folder, copy the whole file, paste it into Neon's SQL Editor, and run it. You should see the four tables created: `users`, `contacts`, `agenda_slots`, `intel`.

## Step 3 — Seed the data

Open `seed.sql` from this folder, paste into the SQL Editor, and run it. This loads the current TEAM, contacts, agenda, and INTEL into the database.

Verify: `SELECT count(*) FROM contacts;` should return 41 (or whatever you've added since).

## Step 4 — Enable the Data API

1. In your Neon project, open **Settings → Data API** (or "API" — wording shifts).
2. Click **Enable Data API** for the branch.
3. Neon will show you:
   - A **base URL** like `https://app-foo-bar-12345.dpl.myneon.app` — this is your `NEON_API_URL`.
   - A **JWT secret** or token-issuing setup. Use Neon's UI to generate a token for the `authenticated` role with no expiry (or a long expiry — say 1 year).
4. Copy the token. This is your `NEON_API_TOKEN`.

If your Neon UI uses different role names than `authenticated`, edit `schema.sql` accordingly and re-run the GRANT block.

## Step 5 — Wire the HTML

Open `chargebyte-pwa.html` and find this block near the top:

```js
const NEON_API_URL   = "";   // e.g. "https://app-foo-bar-12345.dpl.myneon.app"
const NEON_API_TOKEN = "";   // bearer JWT for the `authenticated` role
```

Paste the URL and token from Step 4. Save the file.

## Step 6 — Test

Open `chargebyte-pwa.html` in a browser. Look at the top-right of the header — you should see a small status dot:

- **gray "local"** — `NEON_API_URL` is empty; running offline.
- **orange "loading" / "saving"** — talking to Neon.
- **green "synced"** — last write succeeded.
- **red "error"** — open the browser console for details.

Add a contact, edit a note, toggle "visited our booth" — you should see the dot flicker orange → green. Refresh the page; the change should still be there. Open the SQL Editor and `SELECT * FROM contacts WHERE id = 'cXX'` to confirm.

---

## What syncs and what doesn't

| Data            | Loads from Neon | Saves to Neon  |
| --------------- | --------------- | -------------- |
| Team / users    | ✓               | ✗ (read-only)  |
| Contacts        | ✓               | ✓              |
| People          | ✓ (in contact)  | ✓ (in contact) |
| Notes           | ✓ (in contact)  | ✓ (in contact) |
| Agenda slots    | ✓               | ✓              |
| Agenda assigns  | ✓               | ✓              |
| INTEL bullets   | ✓               | ✗ (read-only)  |

INTEL is read-only at runtime — to update it, edit the seed file or run `INSERT INTO intel ...` directly. Team members are also fixed; if you add someone, run an `INSERT INTO users ...` manually.

## Troubleshooting

- **Status dot says "error" on load.** Check the URL has no trailing slash and the token is correct. CORS errors usually mean the URL is wrong. Look in DevTools → Network tab.
- **`401 Unauthorized` in console.** The token is wrong or has expired. Generate a new one in Neon settings.
- **`406 Not Acceptable`.** PostgREST is fussy about headers — make sure you didn't strip the `Accept: application/json` header.
- **Two team members editing simultaneously.** Last write wins; there's no OT/CRDT layer. The 600ms debounce makes accidental clobber unlikely but not impossible.

## Re-seeding

To wipe and reload:

```sql
TRUNCATE intel, agenda_slots, contacts, users RESTART IDENTITY CASCADE;
```

Then re-run `seed.sql`.
