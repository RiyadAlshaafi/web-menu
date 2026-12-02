import { assertPublicKey, supabaseEnv, type SupabaseEnv } from "./env";

export type CafeRoute =
  | { kind: "active"; env: SupabaseEnv; generation: number }
  | { kind: "maintenance" }
  | { kind: "unreachable" };

// A failed directory lookup must never send a moved cafe back to its old database.
export async function resolveGuestRoute(slug: string): Promise<CafeRoute> {
  const main = supabaseEnv();
  try {
    const response = await fetch(`${main.url}/rest/v1/rpc/resolve_cafe_route`, {
      method: "POST",
      headers: { apikey: main.key, "Content-Type": "application/json", ...(main.key.split(".").length === 3 ? { Authorization: `Bearer ${main.key}` } : {}) },
      body: JSON.stringify({ p_qr_slug: slug }),
      cache: "no-store",
      redirect: "manual",
      signal: AbortSignal.timeout(8000),
    });
    const body: unknown = await response.json();
    // Legacy servers can still serve their existing, unmoved cafes before installation.
    if (response.status === 404 && isRecord(body) && body.code === "PGRST202") return { kind: "active", env: main, generation: 0 };
    if (!response.ok || !isRecord(body) || body.ok !== true) return { kind: "unreachable" };
    if (body.found === false) return { kind: "active", env: main, generation: 0 };
    if (body.found !== true || !Number.isSafeInteger(body.generation) || (body.generation as number) < 1) return { kind: "unreachable" };
    if (body.state === "preparing" || body.state === "frozen") return { kind: "maintenance" };
    if (body.state !== "active") return { kind: "unreachable" };
    if (body.server_id === 1 && body.url === null && body.publishable_key === null) return { kind: "active", env: main, generation: body.generation as number };
    if (!Number.isSafeInteger(body.server_id) || (body.server_id as number) < 2 || (body.server_id as number) > 99 ||
        typeof body.url !== "string" || !/^https:\/\/[a-z0-9-]+\.supabase\.co$/.test(body.url) ||
        typeof body.publishable_key !== "string" || !/^sb_publishable_[A-Za-z0-9_-]+$/.test(body.publishable_key)) return { kind: "unreachable" };
    assertPublicKey(body.publishable_key);
    return { kind: "active", env: { url: body.url, key: body.publishable_key }, generation: body.generation as number };
  } catch {
    return { kind: "unreachable" };
  }
}

function isRecord(value: unknown): value is Record<string, unknown> {
  return value !== null && typeof value === "object" && !Array.isArray(value);
}
