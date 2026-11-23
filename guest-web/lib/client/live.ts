// Live pings from Supabase Realtime: public broadcasts that carry only the changed table's
// name, never row data (supabase/migrations/20261013100000_live_update_pings.sql). The client
// library is loaded after the page is interactive so it stays out of the first bundle.
export type Ping = { topic: string; table: string };

export function subscribeLive(topics: string[], onPing: (ping: Ping) => void, slug: string): () => void {
  if (topics.length === 0) return () => {};
  let stopped = false;
  let cleanup = () => {};
  let signature: string | null = null;
  let refreshing = false;
  let failed = false;
  const changed = () => onPing({ topic: topics.find((topic) => topic.startsWith("menu:")) ?? topics[0], table: "restaurants" });
  const refresh = async () => {
    if (stopped || refreshing) return;
    refreshing = true;
    try {
      const response = await fetch(`/api/guest/route?slug=${encodeURIComponent(slug)}`, { cache: "no-store", signal: AbortSignal.timeout(8000) });
      const body = await response.json();
      if (!response.ok || !body?.ok || !validLiveRoute(body.data)) throw new Error("Route unavailable");
      const { url, key, generation } = body.data;
      const next = `${url}|${key}|${generation}`;
      if (stopped || next === signature) return;
      const { RealtimeClient } = await import("@supabase/realtime-js");
      if (stopped) return;
      const notify = signature !== null || failed;
      cleanup();
      const client = new RealtimeClient(`${url}/realtime/v1`, { params: { apikey: key } });
      const channels = topics.map((topic) =>
        client
          .channel(topic, { config: { broadcast: { self: false }, private: false } })
          .on("broadcast", { event: "change" }, (message: { payload?: { table?: unknown } }) => {
            const table = typeof message.payload?.table === "string" ? message.payload.table : "";
            onPing({ topic, table });
          })
          .subscribe(),
      );
      cleanup = () => {
        for (const channel of channels) void client.removeChannel(channel);
        client.disconnect();
      };
      signature = next;
      failed = false;
      if (notify) changed();
    } catch {
      const notify = signature !== null;
      cleanup();
      cleanup = () => {};
      signature = null;
      if (!stopped && !failed && notify) changed();
      failed = true;
    } finally {
      refreshing = false;
    }
  };
  void refresh();
  const timer = setInterval(() => { if (document.visibilityState === "visible") void refresh(); }, 30_000);
  const visible = () => { if (document.visibilityState === "visible") void refresh(); };
  document.addEventListener("visibilitychange", visible);
  return () => {
    stopped = true;
    clearInterval(timer);
    document.removeEventListener("visibilitychange", visible);
    cleanup();
  };
}

export function validLiveRoute(value: unknown): value is { url: string; key: string; generation: number } {
  if (!value || typeof value !== "object") return false;
  const { url, key, generation } = value as Record<string, unknown>;
  const configured = process.env.NEXT_PUBLIC_SUPABASE_URL?.replace(/\/+$/, "");
  if (typeof url !== "string" || (!/^https:\/\/[a-z0-9-]+\.supabase\.co$/.test(url) && url !== configured) ||
      typeof key !== "string" || !Number.isSafeInteger(generation) || (generation as number) < 0) return false;
  if (/^sb_publishable_[A-Za-z0-9_-]+$/.test(key)) return true;
  try {
    const payload = key.split(".")[1];
    return key.split(".").length === 3 && JSON.parse(atob(payload.replace(/-/g, "+").replace(/_/g, "/"))).role === "anon";
  } catch { return false; }
}

// Guests listen to guest:<slug> (their own table) and menu:<id>, never cafe:<id>, which pings on
// every order in the cafe (load test bug 8). menu:<id> pings only for these tables, plus
// cashier_presence when the cashier comes back (supabase/migrations/20261123100000_guest_menu_topic.sql).
// Decision Q6: staff changes reach the guest within seconds.
export const MENU_TABLES = new Set(["restaurants", "menu_items", "menu_categories", "payment_types"]);
