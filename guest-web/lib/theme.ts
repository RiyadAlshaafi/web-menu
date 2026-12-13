import { brand, brandStyle, contrastRatio, type Brand } from "./color";

// The guest's light / dark choice. Light shows the cafe's own colors as the owner set them. Dark
// keeps the cafe's header and button colors, swaps the page, cards and text for dark ones, and
// lightens the button color where it is used as text so it still reads (4.5:1).

export type Mode = "light" | "dark";

/** Cookie the guest's choice is kept in, so the first HTML already has the right colors. */
export const THEME_COOKIE = "tawla-theme";

export function parseMode(value: string | null | undefined): Mode {
  return value === "dark" ? "dark" : "light";
}

/** Header a Chromium phone sends with its light / dark setting (after Accept-CH asks for it). */
export const COLOR_SCHEME_HINT = "sec-ch-prefers-color-scheme";

/**
 * The first mode: the guest's own saved choice, else the phone's setting from [hint] (`"dark"`,
 * quotes and all, or missing). With no saved choice the page keeps following the phone.
 */
export function initialMode(saved: string | null | undefined, hint: string | null | undefined): { mode: Mode; followSystem: boolean } {
  if (saved === "light" || saved === "dark") return { mode: saved, followSystem: false };
  return { mode: hint?.replace(/"/g, "").trim() === "dark" ? "dark" : "light", followSystem: true };
}

const DARK = {
  page: "#121110",
  card: "#1E1C1A",
  bottomBar: "#191816",
  ink: "#F3F1ED",
  muted: "#ABA59D",
} as const;

// Text and line colors from globals.css @theme, overridden inside the dark wrapper.
const DARK_TOKENS: Record<string, string> = {
  "--color-ink": DARK.ink,
  "--color-muted": DARK.muted,
  "--color-ink-muted": "#CBBDB6",
  "--color-border": "#3A3733",
  "--color-hairline": "#2A2825",
  "--color-line": "#302D29",
  "--color-soft-accent": "#2B221E",
  "--color-step-idle": "#4A4640",
  "--color-peach": "#3A2C25",
  "--color-key": "#262420",
  "--color-cream-dark": "#2A2825",
  "--tawla-mark": "#E4ECF0",
  // Warnings and totals are terracotta text; the light-mode shades are too dark on dark pages.
  "--color-terracotta": "#E8876A",
  "--color-terracotta-dark": "#F2A88F",
};

/** `color` made lighter, just enough to read as text on every dark surface. */
function lightenToRead(color: string, surfaces: string[], minRatio = 4.5): string {
  const reads = (c: string) => surfaces.every((s) => contrastRatio(c, s) >= minRatio);
  if (reads(color)) return color;
  const channels = [1, 3, 5].map((i) => parseInt(color.slice(i, i + 2), 16));
  for (let white = 0.05; white <= 1; white += 0.05) {
    const candidate =
      "#" +
      channels
        .map((c) => Math.round(c + (255 - c) * white).toString(16).padStart(2, "0"))
        .join("")
        .toUpperCase();
    if (reads(candidate)) return candidate;
  }
  return DARK.ink;
}

export function darkBrand(light: Brand): Brand {
  return {
    ...light,
    page: DARK.page,
    card: DARK.card,
    bottomBar: DARK.bottomBar,
    buttonInk: lightenToRead(light.button, [DARK.page, DARK.card, DARK.bottomBar]),
  };
}

type CafeColors = {
  headerColor: string;
  buttonColor: string;
  backgroundColor?: string;
  bottomBarColor?: string;
  cardColor?: string;
};

/** CSS variables for the guest pages in the chosen mode. */
export function themeStyle(cafe: CafeColors, mode: Mode): Record<string, string> {
  const light = brand(cafe.headerColor, cafe.buttonColor, cafe.backgroundColor, cafe.bottomBarColor, cafe.cardColor);
  if (mode === "light") return brandStyle(light);
  const surfaces = [DARK.page, DARK.card, DARK.bottomBar];
  return {
    ...brandStyle(darkBrand(light)),
    ...DARK_TOKENS,
    "--brand-header-ink": lightenToRead(light.header, surfaces),
    colorScheme: "dark",
  };
}
