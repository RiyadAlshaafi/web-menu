import { describe, expect, it } from "vitest";
import { brand, contrastRatio } from "@/lib/color";
import { darkBrand, initialMode, parseMode, themeStyle } from "@/lib/theme";

describe("guest theme", () => {
  it("reads only 'dark' as dark; anything else is the cafe's light colors", () => {
    expect(parseMode("dark")).toBe("dark");
    expect(parseMode("light")).toBe("light");
    expect(parseMode(undefined)).toBe("light");
    expect(parseMode("<script>")).toBe("light");
  });

  it("uses the guest's own choice first, else the phone's light or dark setting", () => {
    expect(initialMode("light", "dark")).toEqual({ mode: "light", followSystem: false });
    expect(initialMode("dark", undefined)).toEqual({ mode: "dark", followSystem: false });
    expect(initialMode(undefined, "dark")).toEqual({ mode: "dark", followSystem: true });
    expect(initialMode(undefined, undefined)).toEqual({ mode: "light", followSystem: true });
    expect(initialMode("junk", "dark")).toEqual({ mode: "dark", followSystem: true });
  });

  it("keeps the cafe's header and button, and lightens button text until it reads on dark", () => {
    const light = brand("#4A0E4E", "#5B0F5F", "", "", "");
    const dark = darkBrand(light);
    expect(dark.header).toBe(light.header);
    expect(dark.button).toBe(light.button);
    for (const surface of [dark.page, dark.card, dark.bottomBar]) {
      expect(contrastRatio(dark.buttonInk, surface)).toBeGreaterThanOrEqual(4.5);
    }
  });

  it("only overrides text colors in dark mode", () => {
    const cafe = { headerColor: "#1B3A4B", buttonColor: "#BA5333" };
    expect(themeStyle(cafe, "light")).not.toHaveProperty("--color-ink");
    expect(themeStyle(cafe, "dark")).toMatchObject({ "--color-ink": "#F3F1ED", colorScheme: "dark" });
  });
});

describe("dark prices", () => {
  it("lightens a dark header color used as price text", async () => {
    const { contrastRatio } = await import("@/lib/color");
    const { themeStyle } = await import("@/lib/theme");
    const style = themeStyle({ headerColor: "#4A0E4E", buttonColor: "#5B0F5F" }, "dark");
    expect(contrastRatio(style["--brand-header-ink"], "#1E1C1A")).toBeGreaterThanOrEqual(4.5);
    expect(themeStyle({ headerColor: "#4A0E4E", buttonColor: "#5B0F5F" }, "light")).not.toHaveProperty("--brand-header-ink");
  });
});
