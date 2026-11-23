// @vitest-environment jsdom
import { act, cleanup, fireEvent, render, screen, waitFor } from "@testing-library/react";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { CAPPU, CARD, SHOT, SLUG, SUGAR, TEA, err, live, mockApi, ok, open, renderGuest, router, storedQty, tabWith } from "./setup";
import { TabScreen } from "@/components/tab-screen";
import { BillScreen } from "@/components/bill-screen";
import { MenuScreen } from "@/components/menu-screen";
import { LanguageScreen, QrError } from "@/components/entry-screens";
import { useGuest } from "@/components/guest-provider";

beforeEach(() => {
  localStorage.clear();
  sessionStorage.clear();
  router.push.mockClear();
  live.handlers = [];
});
afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
  vi.unstubAllEnvs();
  vi.useRealTimers();
});

describe("TabScreen", () => {
  it("shows the order, its status and the ticket total", async () => {
    mockApi(() => ok(tabWith("preparing")));
    await renderGuest(<TabScreen />, { tab: tabWith("preparing"), path: `/t/${SLUG}/tab` });
    expect(screen.getByRole("heading", { name: /^Order #?0*7$/ })).toBeInTheDocument();
    expect(screen.getByRole("list", { name: /Preparing/i })).toBeInTheDocument();
    expect(screen.getByText("Old dish")).toBeInTheDocument();
    expect(screen.getByText(/13\.000/)).toBeInTheDocument();
    expect(screen.getByRole("link", { name: /Table Bill/ })).toHaveAttribute("aria-current", "page");
  });

  it("refuses the bill until the order is served", async () => {
    const calls = mockApi(() => ok(tabWith("preparing")));
    await renderGuest(<TabScreen />, { tab: tabWith("preparing") });
    fireEvent.click(screen.getByRole("button", { name: "Request Bill" }));
    expect(await screen.findByText(/after the waiter marks/)).toBeInTheDocument();
    expect(calls.some((c) => c.url.includes("/bill"))).toBe(false);
  });

  it("opens the bill page once served, without asking for the bill before a payment type is picked", async () => {
    const calls = mockApi((url) => (url.includes("/bill") ? ok({ ok: true }) : ok(tabWith("served"))));
    await renderGuest(<TabScreen />, { tab: tabWith("served") });
    fireEvent.click(screen.getByRole("button", { name: "Request Bill" }));
    await waitFor(() => expect(router.push).toHaveBeenCalledWith(`/t/${SLUG}/bill?lang=en`));
    expect(calls.some((c) => c.url.endsWith("/bill"))).toBe(false);
  });

  it("calls the server, and says so when ordering is paused", async () => {
    const calls = mockApi((url) => (url.includes("call-staff") ? ok({ ok: true }) : ok(tabWith("served"))));
    await renderGuest(<TabScreen />, { tab: tabWith("served") });
    fireEvent.click(screen.getByRole("button", { name: "Call Server" }));
    expect(await screen.findByText("Request sent")).toBeInTheDocument();
    expect(calls.filter((c) => c.url.includes("call-staff"))).toHaveLength(1);
    cleanup();
    await renderGuest(<TabScreen />, { tab: tabWith("served"), status: { ...open, orderingOpen: false } });
    fireEvent.click(screen.getByRole("button", { name: "Call Server" }));
    fireEvent.click(screen.getByRole("button", { name: "Call Staff" }));
    expect(screen.getAllByText(/cashier/i).length).toBeGreaterThan(0);
    expect(calls.filter((c) => c.url.includes("call-staff"))).toHaveLength(1);
  });

  it("edits dishes not sent yet", async () => {
    localStorage.setItem(`tawla-cart:${SLUG}`, JSON.stringify({ [TEA]: 2 }));
    mockApi(() => ok(tabWith("served")));
    await renderGuest(<TabScreen />, { tab: tabWith("served") });
    expect(screen.getByText("New Additions")).toBeInTheDocument();
    fireEvent.click(screen.getByRole("button", { name: "Increase Mint Tea" }));
    expect(storedQty()).toEqual({ [TEA]: 3 });
    fireEvent.click(screen.getByRole("button", { name: "Decrease Mint Tea" }));
    fireEvent.click(screen.getByRole("button", { name: "Decrease Mint Tea" }));
    fireEvent.click(screen.getByRole("button", { name: "Decrease Mint Tea" }));
    expect(localStorage.getItem(`tawla-cart:${SLUG}`)).toBeNull();
  });

  it("shows the choices under sent and unsent dishes, and edits a line with choices", async () => {
    const key = `${CAPPU}|${[SHOT, SUGAR].sort().join(",")}`;
    localStorage.setItem(`tawla-cart:${SLUG}`, JSON.stringify({ [key]: { itemId: CAPPU, on: [SHOT], qty: 1 } }));
    const sent = tabWith("served");
    const order = {
      ...sent.order!,
      lines: [
        ...sent.order!.lines,
        {
          id: "l3", menuItemId: CAPPU, name: "Cappuccino", qty: 1, unitPrice: 7.5, listUnitPrice: 9.5, round: 2,
          choices: [{ id: SUGAR, nameEn: "Sugar", nameAr: "سكر", on: false, price: 0 }, { id: SHOT, nameEn: "Extra shot", nameAr: "جرعة إضافية", on: true, price: 1.5 }],
        },
      ],
    };
    mockApi(() => ok({ ...sent, order }));
    await renderGuest(<TabScreen />, { tab: { ...sent, order } });
    // Once on the sent ticket, once on the unsent card and once on its ticket line.
    expect(screen.getAllByText("– No Sugar")).toHaveLength(3);
    expect(screen.getAllByText("+ Extra shot")).toHaveLength(3);
    expect(screen.getAllByText("1.500 LYD")).toHaveLength(3);
    // 10 + 3 + 7.5 sent, plus 7.5 not sent yet.
    expect(screen.getByText("28.000 LYD")).toBeInTheDocument();
    fireEvent.click(screen.getByRole("button", { name: "Increase Cappuccino" }));
    expect(storedQty()).toEqual({ [key]: 2 });

    cleanup();
    localStorage.clear();
    await renderGuest(<BillScreen />, { tab: { ...sent, order } });
    expect(screen.getByText("– No Sugar")).toBeInTheDocument();
    expect(screen.getByText("+ Extra shot")).toBeInTheDocument();
  });

  it("shows nothing to order yet, and the bill tab is disabled", async () => {
    mockApi(() => ok({ table: { number: "4", status: "free" }, order: null }));
    await renderGuest(<TabScreen />, { tab: { table: { number: "4", status: "free" }, order: null } });
    expect(screen.getByText("No active orders.")).toBeInTheDocument();
    fireEvent.click(screen.getByRole("button", { name: /Table Bill/ }));
    expect(screen.getByText("Place an order first.")).toBeInTheDocument();
  });

  it("confirms a refused dish", async () => {
    const refused = tabWith("served", { awaitingConfirmation: true, refusalNotice: "Mint Tea" });
    const calls = mockApi((url) => (url.includes("/refusal") ? err("cashier_offline") : ok(refused)));
    await renderGuest(<TabScreen />, { tab: refused });
    const alert = screen.getAllByRole("alert").find((a) => a.textContent?.includes("Item removed"))!;
    fireEvent.click(alert.querySelector("button")!);
    await waitFor(() => expect(calls.some((c) => c.url.endsWith("/refusal"))).toBe(true));
    expect(await screen.findByText(/cashier/i, { selector: "p" })).toBeInTheDocument();
  });
});

describe("BillScreen", () => {
  it("adds the service charge to the total", async () => {
    mockApi(() => ok(tabWith("served")));
    await renderGuest(<BillScreen />, { tab: tabWith("served"), path: `/t/${SLUG}/bill` });
    expect(screen.getByText("Service Charge (10%)")).toBeInTheDocument();
    expect(screen.getByText(/1\.300/)).toBeInTheDocument();
    expect(screen.getByText(/14\.300/)).toBeInTheDocument();
    expect(screen.getByText(/Ref/)).toBeInTheDocument();
  });

  it("needs a payment method, then sends it and asks for the bill", async () => {
    const calls = mockApi((url) =>
      url.includes("payment-type") || url.includes("/bill") ? ok({ ok: true }) : ok(tabWith("served", { paymentTypeId: CARD })),
    );
    await renderGuest(<BillScreen />, { tab: tabWith("served") });
    fireEvent.click(screen.getByRole("button", { name: "Confirm and request bill" }));
    expect(await screen.findByText("How will you pay?", { selector: "p" })).toBeInTheDocument();
    fireEvent.change(screen.getByLabelText("How will you pay?"), { target: { value: CARD } });
    await waitFor(() => expect((screen.getByLabelText("How will you pay?") as HTMLSelectElement).value).toBe(CARD));
    expect(calls.find((c) => c.url.endsWith("/payment-type"))!.body).toEqual({ slug: SLUG, typeId: CARD });
    fireEvent.click(screen.getByRole("button", { name: "Confirm and request bill" }));
    await waitFor(() => expect(calls.some((c) => c.url.endsWith("/bill"))).toBe(true));
  });

  it("refuses the bill before serving and reports a failed payment update", async () => {
    const calls = mockApi((url) => (url.includes("payment-type") ? err("rate_limited") : ok(tabWith("ready"))));
    await renderGuest(<BillScreen />, { tab: tabWith("ready") });
    fireEvent.click(screen.getByRole("button", { name: "Confirm and request bill" }));
    expect(await screen.findByText(/after the waiter marks/)).toBeInTheDocument();
    fireEvent.change(screen.getByLabelText("How will you pay?"), { target: { value: CARD } });
    expect(await screen.findByText(/Too many tries/)).toBeInTheDocument();
    expect(calls.some((c) => c.url.endsWith("/bill"))).toBe(false);
  });

  it("shows the paid view after the cashier settles", async () => {
    sessionStorage.setItem(`tawla-had-order:${SLUG}`, "1");
    const free = { table: { number: "4", status: "free" }, order: null };
    mockApi(() => ok(free));
    await renderGuest(<BillScreen />, { tab: free });
    expect(screen.getByText("PAID")).toBeInTheDocument();
    expect(screen.getByText(/Akakus Café/, { selector: "p.text-muted" })).toBeInTheDocument();
  });

  it("shows no orders when the table never ordered", async () => {
    const free = { table: { number: "4", status: "free" }, order: null };
    mockApi(() => ok(free));
    await renderGuest(<BillScreen />, { tab: free });
    expect(screen.getByText("No active orders.")).toBeInTheDocument();
  });
});

describe("live updates and refetching", () => {
  it("blocks ordering with a maintenance message after the cafe starts moving", async () => {
    vi.useFakeTimers();
    mockApi((url) => url.includes("/status") ? err("cafe_maintenance") : ok(tabWith("ready")));
    await renderGuest(<MenuScreen />);
    await act(async () => { await vi.advanceTimersByTimeAsync(30_000); });
    expect(screen.getAllByText(/temporarily closed for maintenance/i).length).toBeGreaterThan(0);
  });
  it("refreshes the tab on a table ping and the menu on a menu ping", async () => {
    vi.stubEnv("NEXT_PUBLIC_SUPABASE_URL", "https://x.supabase.co/");
    vi.stubEnv("NEXT_PUBLIC_SUPABASE_ANON_KEY", "sb_publishable_x");
    Object.defineProperty(window, "requestIdleCallback", { configurable: true, value: (cb: () => void) => setTimeout(cb, 0) });
    Object.defineProperty(window, "cancelIdleCallback", { configurable: true, value: (id: number) => clearTimeout(id) });
    const { menu } = await import("./setup");
    const renamed = menu();
    renamed.items[0].nameEn = "Green Tea";
    const calls = mockApi((url) =>
      url.includes("/menu") ? ok(renamed) : url.includes("/status") ? ok(open) : ok(tabWith("ready")),
    );
    const view = await renderGuest(<TabScreen />, { tab: tabWith("received") });
    await waitFor(() => expect(live.handlers.map((h) => h.topic).sort()).toEqual([`guest:${SLUG}`, "menu:cafe-1"]));
    const fire = (topic: string, table: string) => live.handlers.find((h) => h.topic === topic)!.cb({ payload: { table } });

    act(() => fire(`guest:${SLUG}`, "orders"));
    await screen.findByRole("list", { name: /Ready/i });

    act(() => fire("menu:cafe-1", "shifts")); // not a menu table: ignored even if it came
    act(() => fire("menu:cafe-1", "menu_items"));
    await screen.findByText("Green Tea");
    expect(calls.filter((c) => c.url.includes("/menu"))).toHaveLength(1);
    // A ping reloads under a stamp, so the edge cache cannot hand back the menu from before the change.
    expect(calls.find((c) => c.url.includes("/menu"))!.url).toMatch(/&v=\d+$/);

    Object.assign(renamed.cafe, {
      headerColor: "#173D27",
      buttonColor: "#442266",
      backgroundColor: "#DCEFE2",
      bottomBarColor: "#F4ECE2",
      cardColor: "#FFF2D8",
    });
    act(() => fire("menu:cafe-1", "restaurants"));
    const theme = (view.container.firstElementChild as HTMLElement).style;
    await waitFor(() => expect(theme.getPropertyValue("--brand-header")).toBe("#173D27"));
    expect(theme.getPropertyValue("--brand-button")).toBe("#442266");
    expect(theme.getPropertyValue("--brand-page")).toBe("#DCEFE2");
    expect(theme.getPropertyValue("--brand-bottom-bar")).toBe("#F4ECE2");
    expect(theme.getPropertyValue("--brand-dish-card")).toBe("#FFF2D8");

    act(() => fire("menu:cafe-1", "cashier_presence"));
    await waitFor(() => expect(calls.some((c) => c.url.includes("/status"))).toBe(true));
    view.unmount();
    expect(live.removed).toBeGreaterThan(0);
  });

  it("refetches status and tab, but not a fresh menu, when the page becomes visible again", async () => {
    const { menu } = await import("./setup");
    const calls = mockApi((url) => (url.includes("/status") ? ok(open) : url.includes("/menu") ? ok(menu()) : ok(tabWith("ready"))));
    await renderGuest(<TabScreen />, { tab: tabWith("received") });
    act(() => {
      document.dispatchEvent(new Event("visibilitychange"));
    });
    await screen.findByRole("list", { name: /Ready/i });
    expect(calls.map((c) => new URL(c.url, "http://x").pathname).sort()).toEqual(
      ["/api/guest/claim", "/api/guest/claim", "/api/guest/route", "/api/guest/status", "/api/guest/tab", "/api/guest/visit"],
    );
  });

  it("refetches the menu when the page becomes visible after it went stale", async () => {
    vi.useFakeTimers({ toFake: ["Date"] });
    const { menu } = await import("./setup");
    const calls = mockApi((url) => (url.includes("/status") ? ok(open) : url.includes("/menu") ? ok(menu()) : ok(tabWith("ready"))));
    await renderGuest(<TabScreen />, { tab: tabWith("received") });
    vi.setSystemTime(Date.now() + 5 * 60_000 + 1);
    act(() => {
      document.dispatchEvent(new Event("visibilitychange"));
    });
    await waitFor(() => expect(calls.some((c) => c.url.includes("/menu"))).toBe(true));
    // A plain reload carries no stamp, so it can be served from the shared edge copy.
    expect(calls.find((c) => c.url.includes("/menu"))!.url).not.toContain("&v=");
  });

  it("polls status every 30 seconds", async () => {
    vi.useFakeTimers();
    const calls = mockApi((url) => (url.includes("/status") ? ok({ ...open, orderingOpen: false }) : ok(tabWith("ready"))));
    await renderGuest(<MenuScreen />);
    await act(async () => {
      await vi.advanceTimersByTimeAsync(30_000);
    });
    expect(calls.filter((c) => c.url.includes("/status"))).toHaveLength(1);
    expect(screen.getAllByText(/cashier/i).length).toBeGreaterThan(0);
  });

  it("does not poll status while the page is hidden", async () => {
    vi.useFakeTimers();
    const calls = mockApi((url) => (url.includes("/status") ? ok(open) : ok(tabWith("ready"))));
    await renderGuest(<MenuScreen />);
    const visibility = vi.spyOn(document, "visibilityState", "get").mockReturnValue("hidden");
    await act(async () => {
      await vi.advanceTimersByTimeAsync(120_000);
    });
    expect(calls.filter((c) => c.url.includes("/status"))).toHaveLength(0);
    visibility.mockRestore();
  });
});

describe("entry screens", () => {
  it("lets the guest pick a language and opens the menu in it", () => {
    const assign = vi.fn();
    vi.stubGlobal("location", { ...window.location, assign });
    render(<LanguageScreen slug={SLUG} cafeName="Akakus Café" logoUrl="" tableNumber="4" initial="en" />);
    expect(screen.getByRole("main")).toHaveAttribute("dir", "ltr");
    fireEvent.click(screen.getByRole("button", { name: "العربية" }));
    expect(screen.getByRole("main")).toHaveAttribute("dir", "rtl");
    expect(screen.getByText("اختر لغتك")).toBeInTheDocument();
    fireEvent.click(screen.getByRole("button", { name: "افتح القائمة" }));
    expect(assign).toHaveBeenCalledWith(`/t/${SLUG}?lang=ar`);
  });

  it("explains a bad QR code, or too many tries", () => {
    const reload = vi.fn();
    vi.stubGlobal("location", { ...window.location, reload });
    render(<QrError lang="en" />);
    expect(screen.getByRole("heading", { name: /doesn't match a table/ })).toBeInTheDocument();
    fireEvent.click(screen.getByRole("button", { name: "Try again" }));
    expect(reload).toHaveBeenCalled();
    cleanup();
    render(<QrError lang="ar" rateLimited />);
    expect(screen.getByRole("heading", { name: /محاولات كثيرة/ })).toBeInTheDocument();
  });

  it("useGuest needs the provider", () => {
    const Probe = () => {
      useGuest();
      return null;
    };
    vi.spyOn(console, "error").mockImplementation(() => {});
    expect(() => render(<Probe />)).toThrow(/outside GuestProvider/);
  });
});
