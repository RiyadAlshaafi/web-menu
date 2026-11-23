// @vitest-environment jsdom
import { afterEach, beforeEach, expect, it, vi } from "vitest";
import { subscribeLive } from "@/lib/client/live";

const live = vi.hoisted(() => ({ urls: [] as string[], disconnected: 0 }));
vi.mock("@supabase/realtime-js", () => ({
  RealtimeClient: class {
    constructor(url: string) { live.urls.push(url); }
    channel() { const channel = { on: () => channel, subscribe: () => channel }; return channel; }
    removeChannel() {}
    disconnect() { live.disconnected++; }
  },
}));
let dispose = () => {};
beforeEach(() => { vi.useFakeTimers(); live.urls = []; live.disconnected = 0; });
afterEach(() => { dispose(); vi.useRealTimers(); vi.unstubAllGlobals(); vi.restoreAllMocks(); });

it("reconnects realtime after cutover, disconnects during maintenance and stops on cleanup", async () => {
  let route: unknown = { ok: true, data: { url: "https://old.supabase.co", key: "sb_publishable_old", generation: 1 } };
  let status = 200;
  const fetcher = vi.fn(async () => Response.json(route, { status }));
  vi.stubGlobal("fetch", fetcher);
  const ping = vi.fn();
  dispose = subscribeLive(["menu:one"], ping, "table-slug");
  await vi.advanceTimersByTimeAsync(0);
  expect(live.urls).toEqual(["https://old.supabase.co/realtime/v1"]);
  expect(ping).not.toHaveBeenCalled();
  route = { ok: true, data: { url: "https://new.supabase.co", key: "sb_publishable_new", generation: 2 } };
  await vi.advanceTimersByTimeAsync(30_000);
  expect(live.urls).toEqual(["https://old.supabase.co/realtime/v1", "https://new.supabase.co/realtime/v1"]);
  expect(live.disconnected).toBe(1);
  expect(ping).toHaveBeenLastCalledWith({ topic: "menu:one", table: "restaurants" });
  status = 503;
  route = { ok: false, error: { code: "cafe_maintenance" } };
  await vi.advanceTimersByTimeAsync(30_000);
  expect(live.disconnected).toBe(2);
  expect(live.urls).toHaveLength(2);
  expect(ping).toHaveBeenCalledTimes(2);
  dispose();
  await vi.advanceTimersByTimeAsync(60_000);
  expect(fetcher).toHaveBeenCalledTimes(3);
});
