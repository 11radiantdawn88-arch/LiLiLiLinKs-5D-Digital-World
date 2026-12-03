/* This Source Code Form is subject to the terms of the Mozilla Public
 * License, v. 2.0. If a copy of the MPL was not distributed with this
 * file, You can obtain one at https://mozilla.org/MPL/2.0/. */
# Get the static prototype online quickly

The repository is plain HTML/CSS/JavaScript, so no build command or paid upgrade is needed for a basic static preview.

## Fastest route: Netlify manual deploy

1. Download the repository from GitHub using **Code → Download ZIP**, then extract it.
2. In Netlify, choose **Add new site → Deploy manually** (or the current manual/drag-and-drop deploy option).
3. Drag the extracted site folder's contents into the deploy area. Upload the HTML pages and supporting files at the root; do not upload only a nested folder that hides `index.html`.
4. Open the published `*.netlify.app` URL and verify `index.html`, `store.html`, `affiliate.html`, and `store-owner.html` load.

This publishes the static prototype only. Supabase-backed sign-in, owner claiming, signup attribution, and dashboard data remain inactive until a Supabase project is configured, its migrations are applied, and a private local `supabase-config.js` is supplied. The `supabase-config.js` file is gitignored to avoid committing credentials. Never use a service-role key in the browser.

## Important before public launch

- Configure Supabase Auth's site URL and redirect allowlist for the final Netlify domain.
- Run both SQL migrations in `supabase/migrations/` in filename order.
- Add the verified owner email to `public.store_owner_authorizations` from the Supabase SQL editor using a trusted admin session.
- Test the owner claim with an authorized account and an unrelated verified account.
- Payment processing is not implemented. Do not represent demo commissions as payable funds; real paid order events and payout fulfillment require a trusted server-side payment integration.

No deployment can be triggered from this repository-editing session because no Netlify account or deployment credentials are connected. This guide gives the shortest manual route without requesting or exposing secrets.
