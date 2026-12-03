# LiLiLinKs 5D Digital World

This repository contains the LiLiLinKs 5D browser prototype and the Phase 4 foundation for protected store ownership and creator referrals.

## Phase 4 pages

- `launch.html` — Phase 4 launch portal.
- `index.html` — main 5D world interface.
- `store.html` — digital-store interface.
- `affiliate.html` — free affiliate registration and dashboard.
- `store-owner.html` — verified, server-guarded one-time owner claim.
- `PHASE4_SETUP.md` — Supabase configuration instructions.
- `LIVE_PREVIEW.md` — free static hosting instructions.

## Current status

The static interface is deployable. Live identity, referral attribution, sales, commission balances, and payouts require a configured Supabase project and trusted payment backend.

No page represents demo activity as real money. Never place a Supabase service-role key or database password in browser code or this repository.

## Free static preview

1. Download or clone the repository.
2. Extract all files while keeping `index.html` at the site root.
3. Deploy the folder to Netlify's free drag-and-drop/manual deployment or GitHub Pages.
4. Open `launch.html` or `index.html` and verify the module links.

See `LIVE_PREVIEW.md` for hosting details.

## Supabase configuration

Copy `supabase-config.example.js` to `supabase-config.js`, then replace both placeholders with the project URL and public anon/publishable key. `supabase-config.js` is ignored by Git.

Apply both SQL files in `supabase/migrations/` in filename order to a development project. Configure email confirmation, redirect URLs, and the owner allowlist as described in `PHASE4_SETUP.md`.

## Security boundary

- The browser uses only the public Supabase key.
- Row-level security controls private affiliate and payout records.
- Owner authorization is controlled by a database allowlist managed through the trusted SQL editor.
- Store ownership is assigned atomically once by a database RPC.
- Real sales and payouts must be created or updated only by trusted server-side payment code.

## License

Mozilla Public License 2.0 (`LICENSE`).
