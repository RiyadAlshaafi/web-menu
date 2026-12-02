// Turns the contact details an admin typed (phone, WhatsApp, address, map link, social handles or
// links) into safe links for the guest menu. Runs on the server, so only https:, tel: and known
// hosts ever reach the page; anything that doesn't fit is dropped rather than guessed at.

export type SocialKind = "instagram" | "facebook" | "tiktok" | "snapchat";

export type ContactLink = { href: string; label: string };

export type CafeContact = {
  phone: ContactLink | null;
  whatsapp: ContactLink | null;
  /** The address as typed; `href` opens it in maps (the admin's map link, or a search). */
  place: ContactLink | null;
  socials: (ContactLink & { kind: SocialKind })[];
};

export type RawContact = Partial<Record<"phone" | "whatsapp" | "address" | "map_url" | SocialKind, string>>;

export const NO_CONTACT: CafeContact = { phone: null, whatsapp: null, place: null, socials: [] };

const MAX_TEXT = 300;
const HANDLE = /^[A-Za-z0-9._-]{1,60}$/;

const SOCIALS: { kind: SocialKind; hosts: string[]; profile: (handle: string) => string }[] = [
  { kind: "instagram", hosts: ["instagram.com"], profile: (h) => `https://www.instagram.com/${h}` },
  { kind: "facebook", hosts: ["facebook.com", "fb.com"], profile: (h) => `https://www.facebook.com/${h}` },
  { kind: "tiktok", hosts: ["tiktok.com"], profile: (h) => `https://www.tiktok.com/@${h}` },
  { kind: "snapchat", hosts: ["snapchat.com"], profile: (h) => `https://www.snapchat.com/add/${h}` },
];

function clean(value: string | undefined): string {
  return (value ?? "").trim().slice(0, MAX_TEXT);
}

function httpsUrl(value: string): URL | null {
  try {
    const url = new URL(value);
    return url.protocol === "https:" ? url : null;
  } catch {
    return null;
  }
}

function onHost(url: URL, hosts: string[]): boolean {
  const host = url.hostname.toLowerCase();
  return hosts.some((h) => host === h || host.endsWith(`.${h}`));
}

/** A phone number with 6 to 15 digits, optionally starting with +; null otherwise. */
function phoneLink(value: string): ContactLink | null {
  const compact = value.replace(/[\s().-]/g, "");
  if (!/^\+?\d{6,15}$/.test(compact)) return null;
  return { href: `tel:${compact}`, label: value };
}

/** WhatsApp needs the number with its country code; a leading + or 00 is dropped. */
function whatsappLink(value: string): ContactLink | null {
  const digits = value.replace(/[\s().-]/g, "").replace(/^(\+|00)/, "");
  if (!/^\d{6,15}$/.test(digits)) return null;
  return { href: `https://wa.me/${digits}`, label: value };
}

function placeLink(address: string, mapUrl: string): ContactLink | null {
  const map = httpsUrl(mapUrl);
  if (!address && !map) return null;
  const href = map ? map.toString() : `https://www.google.com/maps/search/?api=1&query=${encodeURIComponent(address)}`;
  return { href, label: address };
}

function socialLink(kind: SocialKind, value: string): (ContactLink & { kind: SocialKind }) | null {
  const social = SOCIALS.find((s) => s.kind === kind);
  if (!social || !value) return null;
  const url = httpsUrl(value);
  if (url) return onHost(url, social.hosts) ? { kind, href: url.toString(), label: kind } : null;
  const handle = value.replace(/^@/, "");
  return HANDLE.test(handle) ? { kind, href: social.profile(handle), label: `@${handle}` } : null;
}

export function contactLinks(raw: RawContact | null | undefined): CafeContact {
  if (!raw) return NO_CONTACT;
  return {
    phone: phoneLink(clean(raw.phone)),
    whatsapp: whatsappLink(clean(raw.whatsapp)),
    place: placeLink(clean(raw.address), clean(raw.map_url)),
    socials: SOCIALS.map((s) => socialLink(s.kind, clean(raw[s.kind]))).filter((link) => link !== null),
  };
}

export function hasContact(contact: CafeContact): boolean {
  return Boolean(contact.phone || contact.whatsapp || contact.place || contact.socials.length > 0);
}
