"use client";

import { useId, type ReactNode } from "react";
import { hasContact, type CafeContact, type ContactLink, type SocialKind } from "@/lib/contact";
import { useGuest } from "./guest-provider";
import { Icon } from "./icons";

// The cafe's contact details on the Contact page: one card of call / WhatsApp / map rows, then a
// row of round social buttons whose icons are drawn in each site's brand color. The buttons and
// card use the cafe's own colors. Links arrive already checked by the server (lib/contact.ts), so they are used as they come.

const SITE_NAMES: Record<SocialKind, string> = {
  instagram: "Instagram",
  facebook: "Facebook",
  tiktok: "TikTok",
  snapchat: "Snapchat",
};

export function CafeContactSection({ contact }: { contact: CafeContact | undefined }) {
  const { text, menu } = useGuest();
  if (!contact || !hasContact(contact)) return null;
  const rows: { link: ContactLink; glyph: ReactNode; caption: string; ltr: boolean }[] = [];
  if (contact.phone) rows.push({ link: contact.phone, glyph: <PhoneGlyph />, caption: text("guestContactCall"), ltr: true });
  if (contact.whatsapp) {
    rows.push({ link: contact.whatsapp, glyph: <ChatGlyph />, caption: text("guestContactWhatsapp"), ltr: true });
  }
  if (contact.place) {
    const label = contact.place.label || text("guestContactMap");
    rows.push({ link: { ...contact.place, label }, glyph: <PinGlyph />, caption: text("guestContactMap"), ltr: false });
  }

  return (
    <section aria-labelledby="find-us" className="px-4 pt-6 pb-3">
      <div className="mb-3 flex items-center gap-3">
        <h3 id="find-us" className="text-base font-extrabold">
          {text("guestFindUs")}
        </h3>
        <span aria-hidden="true" className="h-px flex-1 bg-line" />
      </div>
      {rows.length > 0 && (
        <ul className="divide-y divide-hairline overflow-hidden rounded-2xl border border-border bg-dish-card">
          {rows.map(({ link, glyph, caption, ltr }) => (
            <li key={link.href}>
              <a
                href={link.href}
                {...external(link.href)}
                className="flex min-h-14 items-center gap-3 px-3.5 py-3 transition-colors active:bg-key"
              >
                <span className="grid size-10 shrink-0 place-items-center rounded-full bg-brand/12 text-brand-ink">{glyph}</span>
                <span className="min-w-0 flex-1">
                  <span className="block truncate text-[15px] font-bold">
                    {ltr ? <bdi dir="ltr">{link.label}</bdi> : link.label}
                  </span>
                  <span className="block text-xs text-muted">{caption}</span>
                </span>
                <Icon name="chevron" size={20} className="text-muted" />
              </a>
            </li>
          ))}
        </ul>
      )}
      {contact.socials.length > 0 && (
        <div className="mt-4 flex flex-col items-center gap-2.5">
          <p className="text-xs font-bold tracking-wide text-muted uppercase">{text("guestFollowUs")}</p>
          <ul className="flex flex-wrap justify-center gap-2.5">
            {contact.socials.map((social) => (
              <li key={social.kind}>
                <a
                  href={social.href}
                  {...external(social.href)}
                  aria-label={text("guestSocialOn", { cafe: menu.cafe.name, site: SITE_NAMES[social.kind] })}
                  className="grid size-11 place-items-center rounded-full border border-border bg-dish-card text-brand-ink transition-transform active:scale-95"
                >
                  <SocialGlyph kind={social.kind} />
                </a>
              </li>
            ))}
          </ul>
        </div>
      )}
    </section>
  );
}

function external(href: string) {
  return href.startsWith("https:") ? { target: "_blank", rel: "noopener noreferrer" } : {};
}

type GlyphProps = { children: ReactNode; stroke?: string; fill?: string; strokeWidth?: number };

function Glyph({ children, stroke = "currentColor", fill = "none", strokeWidth = 1.8 }: GlyphProps) {
  return (
    <svg
      viewBox="0 0 24 24"
      width={20}
      height={20}
      aria-hidden="true"
      focusable="false"
      fill={fill}
      stroke={stroke}
      strokeWidth={strokeWidth}
      strokeLinecap="round"
      strokeLinejoin="round"
    >
      {children}
    </svg>
  );
}

function PhoneGlyph() {
  return (
    <Glyph>
      <path d="M5 4h3l2 5-2.5 1.5a11 11 0 0 0 6 6L15 14l5 2v3a2 2 0 0 1-2 2A16 16 0 0 1 3 6a2 2 0 0 1 2-2" />
    </Glyph>
  );
}

function ChatGlyph() {
  return (
    <Glyph>
      <path d="M20 11.5a8 8 0 0 1-11.8 7L4 20l1.5-4.1A8 8 0 1 1 20 11.5z" />
      <path d="M9.5 9.5c0 2.5 2.5 5 5 5" />
    </Glyph>
  );
}

function PinGlyph() {
  return (
    <Glyph>
      <path d="M12 21s-7-6.2-7-11.5a7 7 0 0 1 14 0C19 14.8 12 21 12 21z" />
      <circle cx="12" cy="9.5" r="2.5" />
    </Glyph>
  );
}

// Brand colors for the icon lines. TikTok keeps the page's ink so it reads in light and dark.
const FACEBOOK_BLUE = "#1877f2";
const SNAPCHAT_YELLOW = "#fffc00";
const INSTAGRAM_STOPS = ["#feda75", "#fa7e1e", "#d62976", "#962fbf", "#4f5bd5"];

function SocialGlyph({ kind }: { kind: SocialKind }) {
  const gradientId = `ig-${useId().replace(/:/g, "")}`;
  switch (kind) {
    case "instagram":
      return (
        <Glyph stroke={`url(#${gradientId})`}>
          <defs>
            <linearGradient id={gradientId} x1="0" y1="1" x2="1" y2="0">
              {INSTAGRAM_STOPS.map((color, index) => (
                <stop key={color} offset={index / (INSTAGRAM_STOPS.length - 1)} stopColor={color} />
              ))}
            </linearGradient>
          </defs>
          <rect x="3.5" y="3.5" width="17" height="17" rx="5" />
          <circle cx="12" cy="12" r="4" />
          <circle cx="17.2" cy="6.8" r="0.6" fill={`url(#${gradientId})`} />
        </Glyph>
      );
    case "facebook":
      return (
        <Glyph stroke={FACEBOOK_BLUE} strokeWidth={2.2}>
          <path d="M15 4.5h-1.5A3.5 3.5 0 0 0 10 8v12.5M7.5 11.5h7" />
        </Glyph>
      );
    case "tiktok":
      return (
        <Glyph>
          <path d="M14 3.5v11a3.5 3.5 0 1 1-3.5-3.5" />
          <path d="M14 3.5c.5 2.6 2.4 4.5 5 4.8" />
        </Glyph>
      );
    case "snapchat":
      // Yellow alone would vanish on a light page, so the ghost is yellow with a dark outline, like
      // Snapchat's own logo.
      return (
        <Glyph stroke="#1f1f1f" fill={SNAPCHAT_YELLOW}>
          <path d="M12 3.5c2.9 0 4.8 2.1 4.8 5v2.2l1.6-.5c.5 0 .7.6.3.9l-1.9 1.1c.6 1.7 1.9 3 3.4 3.4-.3.7-1.3 1-2.3 1.1l-.4 1.2c-1-.2-1.9-.2-2.8.3-.8.5-1.6.9-2.7.9s-1.9-.4-2.7-.9c-.9-.5-1.8-.5-2.8-.3l-.4-1.2c-1-.1-2-.4-2.3-1.1 1.5-.4 2.8-1.7 3.4-3.4L5.3 11.1c-.4-.3-.2-.9.3-.9l1.6.5V8.5c0-2.9 1.9-5 4.8-5z" />
        </Glyph>
      );
  }
}
