// @vitest-environment jsdom
import { act, cleanup, fireEvent, screen, waitFor, within } from "@testing-library/react";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { CAPPU, CREAM, SHOT, SLUG, SUGAR, TEA, err, mockApi, ok, open, renderGuest, router, storedQty, tabWith } from "./setup";
import { MenuScreen } from "@/components/menu-screen";

const tabEmpty = { table: { number: "4", status: "free" }, order: null };

beforeEach(() => {
  localStorage.clear();
  sessionStorage.clear();
  router.push.mockClear();
});
afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
  vi.useRealTimers();
});

const addButton = (name: RegExp) => screen.getByRole("button", { name });

describe("MenuScreen", () => {
  it("titles the menu with the cafe's own name in English and Arabic", async () => {
    mockApi(() => ok(tabEmpty));
    await renderGuest(<MenuScreen />);
    expect(screen.getByRole("heading", { name: "Akakus Café Menu" })).toBeInTheDocument();
    expect(screen.queryByText(/Mezzogiorno/)).toBeNull();
    cleanup();

    await renderGuest(<MenuScreen />, { lang: "ar" });
    expect(screen.getByRole("heading", { name: "قائمة Akakus Café" })).toBeInTheDocument();
    expect(screen.queryByText("قائمة الغداء")).toBeNull();
  });

  it("lists dishes, filters by chip and shows the spotlight", async () => {
    mockApi(() => ok(tabEmpty));
    await renderGuest(<MenuScreen />);
    expect(screen.getByText("3 items")).toBeInTheDocument();
    expect(screen.getByRole("button", { name: "Mint Tea" })).toBeInTheDocument(); // spotlight
    expect(screen.getByRole("heading", { name: "Drinks" })).toBeInTheDocument();

    fireEvent.click(screen.getByRole("button", { name: "Food" }));
    expect(screen.getByText("1 items")).toBeInTheDocument();
    expect(screen.queryByRole("button", { name: "Mint Tea" })).toBeNull();

    fireEvent.click(screen.getByRole("button", { name: "Chef's Specials" }));
    expect(screen.getByText("1 items")).toBeInTheDocument();
    fireEvent.click(screen.getByRole("button", { name: "All" }));
    expect(screen.getByText("3 items")).toBeInTheDocument();
    expect(addButton(/^Add Juice/)).toBeDisabled();
  });

  it("shows the photo grid when the cafe picked it, and adding still works", async () => {
    mockApi(() => ok(tabEmpty));
    await renderGuest(<MenuScreen />, { layout: "grid" });
    const lists = screen.getAllByRole("list");
    expect(lists.every((list) => list.classList.contains("grid-cols-2"))).toBe(true);
    expect(screen.getByText("3 items")).toBeInTheDocument();

    fireEvent.click(addButton(/^Add Cappuccino/));
    fireEvent.click(addButton(/^Add Cappuccino/));
    expect(screen.getByLabelText("2 in your order")).toBeInTheDocument();
    expect(addButton(/^Add Juice/)).toBeDisabled();
  });

  it("keeps the default list for a cafe that did not pick the grid", async () => {
    mockApi(() => ok(tabEmpty));
    await renderGuest(<MenuScreen />);
    expect(screen.getAllByRole("list").some((list) => list.classList.contains("grid-cols-2"))).toBe(false);
  });

  it("has a Contact tab in the bottom bar, and no contact block on the menu itself", async () => {
    mockApi(() => ok(tabEmpty));
    await renderGuest(<MenuScreen />);
    expect(within(screen.getByRole("navigation")).getByRole("link", { name: "Contact" })).toHaveAttribute("href", `/t/${SLUG}/contact?lang=en`);
    expect(screen.queryByRole("region", { name: "Find us" })).toBeNull();
  });

  it("closes the dish sheet when the guest pulls it down, and keeps it after a small pull", async () => {
    mockApi(() => ok(tabEmpty));
    await renderGuest(<MenuScreen />);
    fireEvent.click(screen.getAllByRole("button", { name: /^Cappuccino/ })[0]);
    const sheet = screen.getByRole("dialog");
    const pull = (to: number) => {
      fireEvent.touchStart(sheet, { touches: [{ clientY: 100 }] });
      fireEvent.touchMove(sheet, { touches: [{ clientY: 120 }] });
      fireEvent.touchMove(sheet, { touches: [{ clientY: 120 + to }] });
      fireEvent.touchEnd(sheet, { touches: [] });
    };
    pull(20);
    expect(screen.getByRole("dialog")).toBeInTheDocument();
    pull(300);
    await waitFor(() => expect(screen.queryByRole("dialog")).toBeNull());
  });

  it("switches to dark mode from the top bar and remembers it", async () => {
    mockApi(() => ok(tabEmpty));
    const view = await renderGuest(<MenuScreen />);
    const wrapper = view.container.firstElementChild as HTMLElement;
    expect(wrapper.dataset.mode).toBe("light");
    fireEvent.click(within(screen.getByRole("banner")).getByRole("button", { name: "Dark mode" }));
    expect(wrapper.dataset.mode).toBe("dark");
    expect(wrapper.style.getPropertyValue("--color-ink")).toBe("#F3F1ED");
    expect(document.cookie).toContain("tawla-theme=dark");
    expect(within(screen.getByRole("banner")).getByRole("button", { name: "Light mode" })).toHaveAttribute("aria-pressed", "true");
    fireEvent.click(within(screen.getByRole("banner")).getByRole("button", { name: "Light mode" }));
    expect(wrapper.dataset.mode).toBe("light");
  });

  it("opens dark on a phone set to dark until the guest picks a mode", async () => {
    mockApi(() => ok(tabEmpty));
    const darkPhone = vi.spyOn(window, "matchMedia").mockImplementation(
      (query: string) =>
        ({
          matches: query.includes("prefers-color-scheme: dark"),
          media: query,
          addEventListener: () => {},
          removeEventListener: () => {},
        }) as unknown as MediaQueryList,
    );
    document.cookie = "tawla-theme=; max-age=0; path=/";
    try {
      const view = await renderGuest(<MenuScreen />, { followSystem: true });
      const wrapper = view.container.firstElementChild as HTMLElement;
      await waitFor(() => expect(wrapper.dataset.mode).toBe("dark"));
      fireEvent.click(within(screen.getByRole("banner")).getByRole("button", { name: "Light mode" }));
      expect(wrapper.dataset.mode).toBe("light");
      expect(document.cookie).toContain("tawla-theme=light");
    } finally {
      darkPhone.mockRestore();
    }
  });

  it("offers the other language in the top bar", async () => {
    mockApi(() => ok(tabEmpty));
    await renderGuest(<MenuScreen />);
    expect(within(screen.getByRole("banner")).getByRole("button", { name: "العربية" })).toHaveTextContent("ع");
    cleanup();
    await renderGuest(<MenuScreen />, { lang: "ar" });
    expect(within(screen.getByRole("banner")).getByRole("button", { name: "English" })).toHaveTextContent("EN");
  });

  it("closes the dish sheet when the guest pulls it down, and keeps it after a small pull", async () => {
    mockApi(() => ok(tabEmpty));
    await renderGuest(<MenuScreen />);
    fireEvent.click(screen.getAllByRole("button", { name: /^Cappuccino/ })[0]);
    const sheet = screen.getByRole("dialog");
    const pull = (to: number) => {
      fireEvent.touchStart(sheet, { touches: [{ clientY: 100 }] });
      fireEvent.touchMove(sheet, { touches: [{ clientY: 120 }] });
      fireEvent.touchMove(sheet, { touches: [{ clientY: 120 + to }] });
      fireEvent.touchEnd(sheet, { touches: [] });
    };
    pull(20);
    expect(screen.getByRole("dialog")).toBeInTheDocument();
    pull(300);
    await waitFor(() => expect(screen.queryByRole("dialog")).toBeNull());
  });

  it("adds to the cart, reviews and sends the order, then opens the tab", async () => {
    const calls = mockApi((url) =>
      url.includes("/order") ? ok({ orderId: "o1", round: 1 }) : ok(tabWith("received")),
    );
    await renderGuest(<MenuScreen />);
    fireEvent.click(addButton(/^Add Mint Tea/));
    fireEvent.click(addButton(/^Add Mint Tea/));
    fireEvent.click(addButton(/^Add Cappuccino/));
    expect(screen.getByLabelText("2 in your order")).toBeInTheDocument();
    expect(storedQty()).toEqual({ [TEA]: 2, [CAPPU]: 1 });

    fireEvent.click(screen.getByRole("button", { name: /3 items • Cart/ }));
    const sheet = screen.getByRole("dialog");
    // Drop the cappuccino in the review sheet.
    fireEvent.click(within(within(sheet).getByRole("group", { name: "Cappuccino" })).getByRole("button", { name: "Decrease" }));
    fireEvent.click(within(sheet).getByRole("button", { name: /Confirm & Send to Kitchen/ }));

    await waitFor(() => expect(router.push).toHaveBeenCalledWith(`/t/${SLUG}/tab?lang=en`));
    const order = calls.find((c) => c.url.endsWith("/api/guest/order"))!;
    expect(order.method).toBe("POST");
    expect(order.body).toEqual({ slug: SLUG, lines: [{ menuItemId: TEA, qty: 2 }], visitor: expect.stringMatching(/^[A-Za-z0-9-]{16,64}$/) });
    expect(localStorage.getItem(`tawla-cart:${SLUG}`)).toBeNull();
    expect(sessionStorage.getItem(`tawla-had-order:${SLUG}`)).toBe("1");
  });

  it("opens the dish sheet and adds the chosen quantity", async () => {
    mockApi(() => ok(tabEmpty));
    await renderGuest(<MenuScreen />);
    fireEvent.click(screen.getAllByRole("button", { name: /^Cappuccino/ })[0]);
    const sheet = screen.getByRole("dialog", { name: "Cappuccino" });
    expect(within(sheet).getByText("كابتشينو")).toBeInTheDocument();
    fireEvent.click(within(sheet).getByRole("button", { name: "Increase" }));
    fireEvent.click(within(sheet).getByRole("button", { name: /Add to Order/ }));
    expect(screen.queryByRole("dialog")).toBeNull();
    expect(storedQty()).toEqual({ [CAPPU]: 2 });

    fireEvent.click(screen.getByRole("button", { name: "Mint Tea" }));
    fireEvent.keyDown(document, { key: "Escape" });
    expect(screen.queryByRole("dialog")).toBeNull();
  });

  it("lets the guest change ingredients and add extras, priced live, and sends the choices", async () => {
    const calls = mockApi((url) => (url.includes("/order") ? ok({ orderId: "o1", round: 1 }) : ok(tabEmpty)));
    await renderGuest(<MenuScreen />);
    fireEvent.click(screen.getAllByRole("button", { name: /^Cappuccino/ })[0]);
    const sheet = screen.getByRole("dialog", { name: "Cappuccino" });
    const ingredients = within(sheet).getByRole("group", { name: "Ingredients" });
    const extras = within(sheet).getByRole("group", { name: "Extras" });
    expect(within(ingredients).getByRole("checkbox", { name: "Sugar" })).toBeChecked();
    expect(within(ingredients).getByRole("checkbox", { name: /Cinnamon/ })).not.toBeChecked();
    expect(within(extras).getByRole("checkbox", { name: /Extra shot/ })).not.toBeChecked();
    expect(within(extras).getByText("+1.500 LYD")).toBeInTheDocument();
    expect(within(sheet).getByRole("button", { name: /Add to Order • 6.000 LYD/ })).toBeInTheDocument();

    // Removing sugar is free; the shot is charged in full, not at the dish discount.
    fireEvent.click(within(ingredients).getByRole("checkbox", { name: "Sugar" }));
    fireEvent.click(within(extras).getByRole("checkbox", { name: /Extra shot/ }));
    fireEvent.click(within(sheet).getByRole("button", { name: "Increase" }));
    fireEvent.click(within(sheet).getByRole("button", { name: /Add to Order • 15.000 LYD/ }));
    const key = `${CAPPU}|${[SHOT, SUGAR].sort().join(",")}`;
    expect(storedQty()).toEqual({ [key]: 2 });

    // The same dish as it comes is its own line.
    fireEvent.click(addButton(/^Add Cappuccino/));
    expect(storedQty()).toEqual({ [key]: 2, [CAPPU]: 1 });
    expect(screen.getByLabelText("3 in your order")).toBeInTheDocument();

    fireEvent.click(screen.getByRole("button", { name: /3 items • Cart/ }));
    const review = screen.getByRole("dialog", { name: "Verify Your Order" });
    expect(within(review).getByText("– No Sugar")).toBeInTheDocument();
    expect(within(review).getByText("+ Extra shot")).toBeInTheDocument();
    expect(within(review).getAllByText("21.000 LYD")).toHaveLength(2); // subtotal and total
    // Rows are per line: dropping the plain one leaves the changed one.
    fireEvent.click(within(within(review).getAllByRole("group", { name: "Cappuccino" })[1]).getByRole("button", { name: "Decrease" }));
    fireEvent.click(within(review).getByRole("button", { name: /Confirm & Send to Kitchen/ }));
    await waitFor(() => expect(router.push).toHaveBeenCalled());
    const order = calls.find((c) => c.url.endsWith("/api/guest/order"))!;
    expect(order.body).toEqual({ slug: SLUG, lines: [{ menuItemId: CAPPU, qty: 2, on: [SHOT] }], visitor: expect.stringMatching(/^[A-Za-z0-9-]{16,64}$/) });
  });

  it("adds a free extra without a price and shows the sheet in Arabic", async () => {
    mockApi(() => ok(tabEmpty));
    await renderGuest(<MenuScreen />, { lang: "ar" });
    fireEvent.click(screen.getAllByRole("button", { name: /^كابتشينو/ })[0]);
    const sheet = screen.getByRole("dialog", { name: "كابتشينو" });
    expect(within(sheet).getByRole("group", { name: "المكونات" })).toBeInTheDocument();
    const extras = within(sheet).getByRole("group", { name: "الإضافات" });
    expect(within(extras).getByRole("checkbox", { name: "كريمة" })).toBeInTheDocument();
    fireEvent.click(within(extras).getByRole("checkbox", { name: "كريمة" }));
    fireEvent.click(within(sheet).getByRole("button", { name: /6.000 د.ل/ }));
    expect(storedQty()).toEqual({ [`${CAPPU}|${CREAM}`]: 1 });
  });

  it("names the sold-out dishes in the guest's language when the order is refused", async () => {
    localStorage.setItem(`tawla-cart:${SLUG}`, JSON.stringify({ [TEA]: 1 }));
    mockApi((url) => (url.includes("/order") ? err("items_unavailable", ["Mint Tea"]) : ok(tabEmpty)));
    await renderGuest(<MenuScreen />, { lang: "ar" });
    fireEvent.click(screen.getByRole("button", { name: /السلة/ }));
    fireEvent.click(screen.getByRole("button", { name: /تأكيد وإرسال للمطبخ/ }));
    await screen.findByText(/هذه الأطباق لم تعد متوفرة: شاي/);
    expect(router.push).not.toHaveBeenCalled();
  });

  it("pauses ordering when the cashier goes offline", async () => {
    localStorage.setItem(`tawla-cart:${SLUG}`, JSON.stringify({ [TEA]: 1 }));
    mockApi((url) => (url.includes("/order") ? err("cashier_offline") : ok(tabEmpty)));
    await renderGuest(<MenuScreen />);
    fireEvent.click(screen.getByRole("button", { name: /1 items • Cart/ }));
    fireEvent.click(screen.getByRole("button", { name: /Confirm & Send/ }));
    await waitFor(() => expect(screen.getAllByText(/cashier/i).length).toBeGreaterThan(0));
    // Now blocked: the add button only repeats why.
    fireEvent.click(addButton(/^Add Mint Tea/));
    expect(storedQty()).toEqual({ [TEA]: 1 });
  });

  it("blocks adding while ordering is paused from the start", async () => {
    mockApi(() => ok(tabEmpty));
    await renderGuest(<MenuScreen />, { status: { ...open, orderingOpen: false } });
    fireEvent.click(addButton(/^Add Mint Tea/));
    expect(localStorage.getItem(`tawla-cart:${SLUG}`)).toBeNull();
    expect(screen.getAllByText(/cashier/i).length).toBeGreaterThan(0);
  });

  it("shows the empty menu hint", async () => {
    mockApi(() => ok(tabEmpty));
    const { GuestProvider } = await import("@/components/guest-provider");
    const { render } = await import("@testing-library/react");
    const { menu } = await import("./setup");
    render(
      <GuestProvider slug={SLUG} lang="en" initialMenu={{ ...menu(), items: [], categories: [] }} initialStatus={open} initialTab={null}>
        <MenuScreen />
      </GuestProvider>,
    );
    expect(screen.getByText(/menu/i, { selector: "p" })).toBeInTheDocument();
  });
});

describe("location check", () => {
  const located = { ...open, location: { enabled: true, radiusM: 50 } };
  const geo = (impl: (ok: PositionCallback, fail: PositionErrorCallback) => void) =>
    Object.defineProperty(navigator, "geolocation", { configurable: true, value: { getCurrentPosition: impl } });

  it("sends the checked position with the order", async () => {
    geo((ok) => ok({ coords: { latitude: 32.9, longitude: 13.18, accuracy: 12 } } as GeolocationPosition));
    localStorage.setItem(`tawla-cart:${SLUG}`, JSON.stringify({ [TEA]: 1 }));
    const calls = mockApi((url) =>
      url.includes("/location")
        ? ok({ enabled: true, status: "allowed" })
        : url.includes("/order")
          ? ok({ orderId: "o1", round: 1 })
          : ok(tabWith("received")),
    );
    await renderGuest(<MenuScreen />, { status: located });
    await waitFor(() => expect(calls.some((c) => c.url.includes("/location"))).toBe(true));
    await waitFor(() => expect(screen.queryByText(/Checking your location/)).toBeNull());
    fireEvent.click(screen.getByRole("button", { name: /1 items • Cart/ }));
    fireEvent.click(screen.getByRole("button", { name: /Confirm & Send/ }));
    await waitFor(() => expect(router.push).toHaveBeenCalled());
    const order = calls.find((c) => c.url.endsWith("/order"))!;
    expect(order.body).toMatchObject({ lat: 32.9, lng: 13.18, accuracy: 12 });
    expect(calls.filter((c) => c.url.includes("/location"))).toHaveLength(1); // cached point reused
  });

  it("asks for the table with the checked position once the phone is at the cafe", async () => {
    geo((ok) => ok({ coords: { latitude: 32.9, longitude: 13.18, accuracy: 12 } } as GeolocationPosition));
    const calls = mockApi((url) =>
      url.includes("/location")
        ? ok({ enabled: true, status: "allowed" })
        : url.endsWith("/claim")
          ? ok({ role: "owner" })
          : ok(tabEmpty),
    );
    await renderGuest(<MenuScreen />, { status: located });
    await waitFor(() =>
      expect(calls.some((c) => c.url.endsWith("/claim") && "lat" in (c.body as object))).toBe(true),
    );
    const withPosition = calls.filter((c) => c.url.endsWith("/claim") && "lat" in (c.body as object));
    expect(withPosition.at(-1)!.body).toMatchObject({ slug: SLUG, lat: 32.9, lng: 13.18, accuracy: 12 });
  });

  it("does not send a position for a phone that is too far, and keeps ordering blocked by distance", async () => {
    geo((ok) => ok({ coords: { latitude: 1, longitude: 1, accuracy: 5 } } as GeolocationPosition));
    const calls = mockApi((url) =>
      url.includes("/location")
        ? ok({ enabled: true, status: "too_far" })
        : url.endsWith("/claim")
          ? ok({ role: "none" })
          : ok(tabEmpty),
    );
    await renderGuest(<MenuScreen />, { status: located });
    await screen.findByText(/too far from the cafe/);
    expect(calls.filter((c) => c.url.endsWith("/claim")).every((c) => !("lat" in (c.body as object)))).toBe(true);
    expect(screen.queryByText(/Someone else at this table/)).toBeNull();
  });

  it("says too far and lets the guest retry", async () => {
    geo((ok) => ok({ coords: { latitude: 1, longitude: 1, accuracy: 5 } } as GeolocationPosition));
    const calls = mockApi((url) => (url.includes("/location") ? ok({ enabled: true, status: "too_far" }) : ok(tabEmpty)));
    await renderGuest(<MenuScreen />, { status: located });
    await screen.findByText(/too far from the cafe/);
    fireEvent.click(screen.getByRole("button", { name: "Retry" }));
    await waitFor(() => expect(calls.filter((c) => c.url.includes("/location"))).toHaveLength(2));
  });

  it("explains a denied permission with the iPhone hint", async () => {
    geo((_ok, fail) => fail({ code: 1 } as GeolocationPositionError));
    mockApi(() => ok(tabEmpty));
    await renderGuest(<MenuScreen />, { status: located });
    await screen.findByText(/Location is needed/);
    expect(screen.getByText(/On iPhone/)).toBeInTheDocument();
    expect(screen.getByRole("button", { name: "Allow location" })).toBeInTheDocument();
  });

  it("treats a failed check as unavailable, and picks up a check staff switched off", async () => {
    geo((ok) => ok({ coords: { latitude: 1, longitude: 1, accuracy: 5 } } as GeolocationPosition));
    let verdict: unknown = err("server_error");
    let status = located;
    mockApi((url) => (url.includes("/location") ? verdict : url.includes("/status") ? ok(status) : ok(tabEmpty)));
    await renderGuest(<MenuScreen />, { status: located });
    await screen.findByText(/Couldn't|location/i, { selector: "p.font-bold" });
    verdict = ok({ enabled: false, radiusM: 0, status: null });
    status = open;
    await act(async () => fireEvent.click(screen.getByRole("button", { name: "Retry" })));
    await waitFor(() => expect(screen.queryByRole("button", { name: "Retry" })).toBeNull());
    fireEvent.click(addButton(/^Add Mint Tea/));
    expect(storedQty()).toEqual({ [TEA]: 1 });
  });

  it("re-checks an expired position at send: sends without one if staff switched the check off, explains a refusal", async () => {
    geo((ok) => ok({ coords: { latitude: 1, longitude: 1, accuracy: 5 } } as GeolocationPosition));
    let verdict: unknown = ok({ enabled: true, radiusM: 50, status: "allowed" });
    const calls = mockApi((url) =>
      url.includes("/location")
        ? verdict
        : url.includes("/status")
          ? ok(located)
          : url.includes("/order")
            ? ok({ orderId: "o1", round: 1 })
            : ok(tabWith("received")),
    );
    vi.useFakeTimers({ toFake: ["Date"] });
    localStorage.setItem(`tawla-cart:${SLUG}`, JSON.stringify({ [TEA]: 1 }));
    const send = async () => {
      await screen.findByRole("button", { name: /1 items • Cart/ });
      vi.setSystemTime(Date.now() + 11 * 60_000); // the checked position has expired
      fireEvent.click(screen.getByRole("button", { name: /1 items • Cart/ }));
      fireEvent.click(screen.getByRole("button", { name: /Confirm & Send/ }));
    };
    await renderGuest(<MenuScreen />, { status: located });
    await waitFor(() => expect(screen.queryByText(/Checking your location/)).toBeNull());

    verdict = ok({ enabled: false, radiusM: 0, status: null });
    await send();
    await waitFor(() => expect(router.push).toHaveBeenCalled());
    const order = calls.find((c) => c.url.endsWith("/order"))!;
    expect(order.body).toEqual({ slug: SLUG, lines: [{ menuItemId: TEA, qty: 1 }], visitor: expect.stringMatching(/^[A-Za-z0-9-]{16,64}$/) });

    cleanup();
    localStorage.setItem(`tawla-cart:${SLUG}`, JSON.stringify({ [TEA]: 1 }));
    verdict = ok({ enabled: true, radiusM: 50, status: "allowed" });
    await renderGuest(<MenuScreen />, { status: located });
    await waitFor(() => expect(screen.queryByText(/Checking your location/)).toBeNull());
    verdict = ok({ enabled: true, radiusM: 50, status: "too_far" });
    await send();
    await waitFor(() => expect(screen.getAllByText(/too far from the cafe/).length).toBe(2)); // banner and toast
    expect(calls.filter((c) => c.url.endsWith("/order"))).toHaveLength(1);
  });
});


describe("table ownership", () => {
  const VIEW_ONLY = /Someone else at this table is placing the order/;

  it("asks the server who owns the table when the page opens, with the browser's own id", async () => {
    const calls = mockApi((url) => (url.endsWith("/claim") ? ok({ role: "owner" }) : ok(tabEmpty)));
    await renderGuest(<MenuScreen />);
    await waitFor(() => expect(calls.some((c) => c.url.endsWith("/api/guest/claim"))).toBe(true));
    const claim = calls.find((c) => c.url.endsWith("/api/guest/claim"))!;
    expect(claim.method).toBe("POST");
    expect(claim.body).toEqual({ slug: SLUG, visitor: expect.stringMatching(/^[A-Za-z0-9-]{16,64}$/) });
    expect(screen.queryByText(VIEW_ONLY)).toBeNull();
    fireEvent.click(addButton(/^Add Mint Tea/));
    expect(storedQty()).toEqual({ [TEA]: 1 });
  });

  it("lets a second phone look at the menu but not order", async () => {
    mockApi((url) => (url.endsWith("/claim") ? ok({ role: "viewer" }) : ok(tabEmpty)));
    await renderGuest(<MenuScreen />);
    expect(await screen.findByText(VIEW_ONLY)).toBeInTheDocument();
    expect(screen.getByRole("button", { name: "Mint Tea" })).toBeInTheDocument();
    fireEvent.click(addButton(/^Add Mint Tea/));
    expect(storedQty()).toEqual({});
    expect(screen.getAllByText(VIEW_ONLY).length).toBeGreaterThan(1); // banner and toast
  });

  it("keeps ordering open when the answer never comes: the server still decides", async () => {
    mockApi((url) => (url.endsWith("/claim") ? err("server_error") : ok(tabEmpty)));
    await renderGuest(<MenuScreen />);
    fireEvent.click(addButton(/^Add Mint Tea/));
    expect(storedQty()).toEqual({ [TEA]: 1 });
    expect(screen.queryByText(VIEW_ONLY)).toBeNull();
  });

  it("turns view-only when the server refuses the order because another phone owns the table", async () => {
    const calls = mockApi((url) => {
      if (url.endsWith("/claim")) return ok({ role: "owner" });
      if (url.endsWith("/order")) return err("not_table_owner");
      return ok(tabEmpty);
    });
    await renderGuest(<MenuScreen />);
    fireEvent.click(addButton(/^Add Mint Tea/));
    fireEvent.click(screen.getByRole("button", { name: /1 items • Cart/ }));
    fireEvent.click(within(screen.getByRole("dialog")).getByRole("button", { name: /Confirm & Send to Kitchen/ }));
    expect(await screen.findAllByText(VIEW_ONLY)).not.toHaveLength(0);
    expect(calls.filter((c) => c.url.endsWith("/order"))).toHaveLength(1);
    expect(router.push).not.toHaveBeenCalled();
  });
});
