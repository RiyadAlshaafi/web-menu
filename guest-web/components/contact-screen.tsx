"use client";

import { hasContact } from "@/lib/contact";
import { CafeContactSection } from "./cafe-contact";
import { BottomNav, Header, Toast } from "./chrome";
import { useGuest } from "./guest-provider";
import { CafeBadge, EmptyHint } from "./parts";

// The Contact tab, on every cafe: the cafe's logo on a band of its header color, its name, how to
// reach it (call, WhatsApp, map) and its social accounts, then who made the menu.
export function ContactScreen() {
  const { menu, text } = useGuest();
  const { name, logoUrl, contact } = menu.cafe;
  const filled = Boolean(contact && hasContact(contact));

  return (
    <div className="mx-auto flex min-h-dvh max-w-[430px] flex-col bg-page">
      <Header />
      <main className="flex-1">
        <div aria-hidden="true" className="h-12 rounded-b-[28px] bg-brand-header" />
        <div className="-mt-11 flex flex-col items-center px-4 text-center">
          <CafeBadge name={name} logoUrl={logoUrl} size={88} className="bg-dish-card text-ink shadow-md ring-4 ring-page" />
          <h2 className="mt-3 text-[22px] font-extrabold tracking-tight">{name}</h2>
        </div>
        {filled ? <CafeContactSection contact={contact} /> : <EmptyHint>{text("guestNoContact")}</EmptyHint>}
        <DeveloperCard />
      </main>
      <BottomNav />
      <Toast />
    </div>
  );
}

const DEVELOPER_URL = "https://aatytech.com";

// Who built the menu, for cafe owners who see it and want one. Quiet, below the cafe's own details.
function DeveloperCard() {
  const { text } = useGuest();
  return (
    <aside className="mx-4 mt-6 mb-6 rounded-2xl border border-dashed border-border px-4 py-3.5 text-center">
      <p className="text-[13px] text-muted">{text("guestDevAsk")}</p>
      <p className="mt-1 text-sm">
        <span className="text-muted">{text("guestDevBy")} </span>
        <a
          href={DEVELOPER_URL}
          target="_blank"
          rel="noopener noreferrer"
          dir="ltr"
          className="font-extrabold text-brand-ink underline decoration-1 underline-offset-4"
        >
          aatytech.com
        </a>
      </p>
    </aside>
  );
}
