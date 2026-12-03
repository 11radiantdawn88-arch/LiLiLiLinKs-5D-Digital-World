const json = (statusCode, body) => ({
  statusCode,
  headers: { "content-type": "application/json; charset=utf-8", "cache-control": "no-store" },
  body: JSON.stringify(body),
});

export default async (request) => {
  if (request.httpMethod !== "POST") {
    return json(405, { error: "Method not allowed" });
  }

  const siteUrl = process.env.SITE_URL;
  const secretKey = process.env.STRIPE_SECRET_KEY;
  const allowedPrices = (process.env.STRIPE_ALLOWED_PRICE_IDS || "")
    .split(",")
    .map((value) => value.trim())
    .filter(Boolean);

  if (!siteUrl || !secretKey || allowedPrices.length === 0) {
    return json(503, { error: "Checkout is not configured" });
  }

  let site;
  try {
    site = new URL(siteUrl);
    if (site.protocol !== "https:") throw new Error("HTTPS required");
  } catch {
    return json(503, { error: "Checkout is not configured" });
  }

  if (!/^sk_(test|live)_[A-Za-z0-9]+$/.test(secretKey)) {
    return json(503, { error: "Checkout is not configured" });
  }

  const origin = request.headers.origin || request.headers.Origin;
  if (!origin || origin !== site.origin) {
    return json(403, { error: "Request origin not allowed" });
  }

  let input;
  try {
    if (!request.body || request.body.length > 4096) throw new Error("Invalid request");
    input = JSON.parse(request.body);
  } catch {
    return json(400, { error: "Invalid request body" });
  }

  const priceId = typeof input.priceId === "string" ? input.priceId : "";
  const quantity = Number(input.quantity ?? 1);
  if (!allowedPrices.includes(priceId) || !Number.isInteger(quantity) || quantity < 1 || quantity > 5) {
    return json(400, { error: "Invalid product or quantity" });
  }

  const form = new URLSearchParams({
    mode: "payment",
    "line_items[0][price]": priceId,
    "line_items[0][quantity]": String(quantity),
    success_url: new URL("/store.html?checkout=success", site).toString(),
    cancel_url: new URL("/store.html?checkout=cancelled", site).toString(),
  });

  try {
    const response = await fetch("https://api.stripe.com/v1/checkout/sessions", {
      method: "POST",
      headers: {
        authorization: `Bearer ${secretKey}`,
        "content-type": "application/x-www-form-urlencoded",
        "idempotency-key": crypto.randomUUID(),
      },
      body: form,
      signal: AbortSignal.timeout(10000),
    });
    const session = await response.json();
    if (!response.ok || typeof session.url !== "string") {
      console.error("Stripe Checkout session creation failed", response.status);
      return json(502, { error: "Could not start checkout" });
    }
    return json(200, { url: session.url });
  } catch {
    return json(502, { error: "Could not reach the payment provider" });
  }
};
