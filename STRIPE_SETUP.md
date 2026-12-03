# Stripe Checkout setup (Netlify)

The repository includes a server-side Netlify Function at `/.netlify/functions/create-checkout`. It creates a Stripe-hosted Checkout Session only for Stripe Price IDs explicitly allowlisted in server environment variables. The browser must never receive a Stripe secret key or choose an amount.

## Required Netlify environment variables

Set these in the Netlify site dashboard under **Site configuration → Environment variables**; do not commit them or paste secret keys into GitHub:

- `STRIPE_SECRET_KEY`: your Stripe **secret** key (`sk_test_...` for testing first; use `sk_live_...` only after you've tested and are ready).
- `STRIPE_ALLOWED_PRICE_IDS`: comma-separated Stripe Price IDs (`price_...`) created in your Stripe account. Only these products can be purchased through this function.
- `SITE_URL`: the exact deployed HTTPS origin, for example `https://your-site.netlify.app` (no trailing path).

Deploy the site after setting variables. Netlify Functions require Netlify hosting; the endpoint does not run from a `file://` preview or a plain static host without compatible functions.

## Important: the key shared in chat

The `pk_live_...` value shared in chat is a **publishable key**. It is intended for public client-side use and cannot create Checkout Sessions or authorize charges by itself. This implementation deliberately does not embed it because this server-hosted Checkout flow does not need a browser Stripe key. Never share or commit an `sk_...` secret key. If you shared a secret key by mistake, revoke it in Stripe immediately and create a replacement.

## Before accepting real payments

1. Create products and prices in Stripe; test with `sk_test_...` and test-mode Price IDs first.
2. Add test-mode key and test Price IDs to Netlify environment variables, deploy, and test the complete checkout/cancel flow.
3. Connect the store's product buttons to POST `{ "priceId": "price_...", "quantity": 1 }` to `/.netlify/functions/create-checkout`, then redirect the browser to the returned `url`. The server allowlist—not a client-supplied amount—determines which products can be charged.
4. Implement and verify a Stripe webhook before granting downloads, recording paid orders, or crediting affiliate commissions. A success redirect is not proof of payment. Keep webhook signature verification and any fulfillment credentials server-side.
5. Publish refund, support, terms, privacy, and digital-goods policies before production use.
6. Only after test mode succeeds, configure live-mode keys and live Price IDs in the Netlify environment and redeploy.

This is checkout-session scaffolding, not a live payment connection. The current LiLiStore page does not yet have a configured product catalog, Stripe Price IDs, deployed Netlify Functions, verified webhook, or fulfillment system. No payment should be represented as complete until those pieces are implemented and tested.
