import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { resolveGuestRoute } from "@/lib/server/cafe-route";
import { callRpc } from "@/lib/server/rpc";
import { GET } from "@/app/api/guest/route/route";
import { validLiveRoute } from "@/lib/client/live";
import { freshLimits, get, setEnv, SLUG } from "../api/helpers";

const target = { ok: true, found: true, server_id: 2, generation: 2, state: "active", url: "https://target.supabase.co", publishable_key: "sb_publishable_target" };
beforeEach(() => { setEnv(); freshLimits(); });
afterEach(() => { vi.unstubAllGlobals(); vi.unstubAllEnvs(); vi.restoreAllMocks(); });

describe("cafe routing", () => {
  it("resolves every guest operation and forwards only to its registered destination", async () => {
    const calls: { url: string; init?: RequestInit }[] = [];
    vi.stubGlobal("fetch", vi.fn(async (url, init) => {
      calls.push({ url: String(url), init });
      return Response.json(String(url).endsWith("resolve_cafe_route") ? target : { ok: true });
    }));
    expect(await callRpc("guest_call_staff", { p_qr_slug: SLUG })).toEqual({ kind: "ok", body: { ok: true } });
    expect(calls).toHaveLength(2);
    expect(calls[0].url).toBe("https://example.supabase.co/rest/v1/rpc/resolve_cafe_route");
    expect(JSON.parse(calls[0].init!.body as string)).toEqual({ p_qr_slug: SLUG });
    expect(calls[1].url).toBe("https://target.supabase.co/rest/v1/rpc/guest_call_staff");
    expect(new Headers(calls[1].init!.headers).get("apikey")).toBe("sb_publishable_target");
    expect(calls.every((call) => call.init?.redirect === "manual")).toBe(true);
  });

  it.each(["preparing", "frozen"])("blocks writes while %s without contacting the destination", async (state) => {
    const fetcher = vi.fn(async () => Response.json({ ...target, state }));
    vi.stubGlobal("fetch", fetcher);
    expect(await callRpc("send_table_cart", { p_qr_slug: SLUG })).toEqual({ kind: "db_error", message: "cafe_maintenance" });
    expect(fetcher).toHaveBeenCalledTimes(1);
    const response = await GET(get(`/api/guest/route?slug=${SLUG}`));
    expect(response.status).toBe(503);
    expect(response.headers.get("cache-control")).toBe("no-store");
  });

  it.each([
    { ...target, url: "https://target.supabase.co.evil.test" },
    { ...target, url: "http://127.0.0.1" },
    { ...target, url: "https://target.supabase.co/path" },
    { ...target, publishable_key: ["sb", "secret", "never_forward"].join("_") },
    { ...target, generation: -1 },
    { ok: true },
  ])("does not fall back to the main server for an invalid route", async (body) => {
    const fetcher = vi.fn(async () => Response.json(body));
    vi.stubGlobal("fetch", fetcher);
    expect(await callRpc("guest_menu", { p_qr_slug: SLUG })).toEqual({ kind: "unreachable" });
    expect(fetcher).toHaveBeenCalledTimes(1);
  });

  it("fails closed on a directory outage", async () => {
    vi.stubGlobal("fetch", vi.fn(async () => { throw new TypeError("offline"); }));
    expect(await resolveGuestRoute(SLUG)).toEqual({ kind: "unreachable" });
  });

  it("supports an unmoved main cafe and an explicitly missing legacy RPC", async () => {
    vi.stubGlobal("fetch", vi.fn(async () => Response.json({ ok: true, found: false })));
    expect(await resolveGuestRoute(SLUG)).toMatchObject({ kind: "active", generation: 0, env: { url: "https://example.supabase.co" } });
    vi.stubGlobal("fetch", vi.fn(async () => Response.json({ code: "PGRST202" }, { status: 404 })));
    expect(await resolveGuestRoute(SLUG)).toMatchObject({ kind: "active", generation: 0 });
    vi.stubGlobal("fetch", vi.fn(async () => Response.json({}, { status: 404 })));
    expect(await resolveGuestRoute(SLUG)).toEqual({ kind: "unreachable" });
  });

  it("rechecks the directory after cutover instead of retaining an old route", async () => {
    let current = { ...target };
    vi.stubGlobal("fetch", vi.fn(async () => Response.json(current)));
    expect(await resolveGuestRoute(SLUG)).toMatchObject({ kind: "active", generation: 2 });
    current = { ...target, generation: 3, url: "https://new-target.supabase.co" };
    expect(await resolveGuestRoute(SLUG)).toMatchObject({ kind: "active", generation: 3, env: { url: current.url } });
  });

  it("returns only public live connection settings with no browser cache", async () => {
    vi.stubGlobal("fetch", vi.fn(async () => Response.json({ ...target, owner_email: "private@example.test" })));
    const response = await GET(get(`/api/guest/route?slug=${SLUG}`));
    expect(response.headers.get("cache-control")).toBe("no-store");
    expect(await response.json()).toEqual({ ok: true, data: { url: target.url, key: target.publishable_key, generation: 2 }, error: null });
  });

  it("validates public realtime destinations and rejects privileged JWTs", () => {
    expect(validLiveRoute({ url: target.url, key: target.publishable_key, generation: 2 })).toBe(true);
    const jwt = (role: string) => `e30.${Buffer.from(JSON.stringify({ role })).toString("base64url")}.sig`;
    expect(validLiveRoute({ url: target.url, key: jwt("anon"), generation: 2 })).toBe(true);
    expect(validLiveRoute({ url: target.url, key: jwt(["service", "role"].join("_")), generation: 2 })).toBe(false);
    expect(validLiveRoute({ url: "https://evil.test", key: target.publishable_key, generation: 2 })).toBe(false);
  });
});
