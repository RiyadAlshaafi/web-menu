// @vitest-environment jsdom
import { cleanup, screen, within } from "@testing-library/react";
import { afterEach, describe, expect, it, vi } from "vitest";
import { SLUG, mockApi, ok, renderGuest } from "./setup";
import { ContactScreen } from "@/components/contact-screen";
import { contactLinks } from "@/lib/contact";

afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
});

describe("ContactScreen", () => {
  it("shows the cafe, its call / map links and socials, with the Contact tab selected", async () => {
    mockApi(() => ok({ table: { number: "4", status: "free" }, order: null }));
    const contact = contactLinks({ phone: "0919806868", address: "Benghazi", instagram: "mycafe" });
    await renderGuest(<ContactScreen />, { contact, path: `/t/${SLUG}/contact` });
    expect(screen.getByRole("heading", { level: 2, name: "Akakus Café" })).toBeInTheDocument();
    const section = screen.getByRole("region", { name: "Find us" });
    expect(within(section).getByRole("link", { name: /0919806868/ })).toHaveAttribute("href", "tel:0919806868");
    expect(within(section).getByRole("link", { name: /Benghazi/ })).toHaveAttribute("target", "_blank");
    expect(within(section).getByRole("link", { name: "Akakus Café on Instagram" })).toHaveAttribute("href", "https://www.instagram.com/mycafe");
    expect(within(screen.getByRole("navigation")).getByRole("link", { name: "Contact" })).toHaveAttribute("aria-current", "page");
  });

  it("credits the developer with a link to aatytech.com on every cafe", async () => {
    mockApi(() => ok({ table: { number: "4", status: "free" }, order: null }));
    await renderGuest(<ContactScreen />, { path: `/t/${SLUG}/contact` });
    const link = screen.getByRole("link", { name: "aatytech.com" });
    expect(link).toHaveAttribute("href", "https://aatytech.com");
    expect(link).toHaveAttribute("rel", "noopener noreferrer");
  });

  it("says so when the cafe has no contact details", async () => {
    mockApi(() => ok({ table: { number: "4", status: "free" }, order: null }));
    await renderGuest(<ContactScreen />, { path: `/t/${SLUG}/contact`, lang: "ar" });
    expect(screen.getByText("لم يُضف المقهى بيانات التواصل بعد.")).toBeInTheDocument();
  });
});
