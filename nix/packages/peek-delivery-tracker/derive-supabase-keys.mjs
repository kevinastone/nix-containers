// Derives deterministic Supabase HS256 JWTs (`anon` and `service_role`) from
// `JWT_SECRET` when `SUPABASE_PUBLISHABLE_KEY` / `SUPABASE_SERVICE_ROLE_KEY`
// are not explicitly provided. Preloaded via `node --import` before `server.js`
// so Kubernetes deployments only need a single generated `JWT_SECRET`.
import { createHmac } from "node:crypto";

const secret = process.env.JWT_SECRET?.trim();

if (secret) {
  const header = Buffer.from(JSON.stringify({ alg: "HS256", typ: "JWT" })).toString("base64url");
  const sign = (role) => {
    const payload = Buffer.from(
      JSON.stringify({
        role,
        iss: "supabase",
        iat: 1704067200,
        exp: 4102444800,
      }),
    ).toString("base64url");
    const signature = createHmac("sha256", secret)
      .update(`${header}.${payload}`)
      .digest("base64url");
    return `${header}.${payload}.${signature}`;
  };

  if (!process.env.SUPABASE_PUBLISHABLE_KEY?.trim()) {
    process.env.SUPABASE_PUBLISHABLE_KEY = sign("anon");
  }
  if (!process.env.SUPABASE_SERVICE_ROLE_KEY?.trim()) {
    process.env.SUPABASE_SERVICE_ROLE_KEY = sign("service_role");
  }
}
