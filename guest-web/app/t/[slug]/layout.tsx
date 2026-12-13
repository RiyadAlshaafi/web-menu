import { GuestProvider } from "@/components/guest-provider";
import { QrError } from "@/components/entry-screens";
import { cookies, headers } from "next/headers";
import { loadTable, loadTableState, pageLang } from "@/lib/server/page";
import { COLOR_SCHEME_HINT, THEME_COOKIE, initialMode } from "@/lib/theme";

export default async function TableLayout({ children, params }: LayoutProps<"/t/[slug]">) {
  const { slug } = await params;
  const [load, chosen] = await Promise.all([loadTable(slug), pageLang()]);
  const lang = chosen ?? "en";
  if (load.kind !== "ok") return <QrError lang={lang} rateLimited={load.kind === "rate_limited"} maintenance={load.kind === "maintenance"} />;
  const { status, tab } = await loadTableState(slug);
  const [jar, sent] = await Promise.all([cookies(), headers()]);
  const { mode, followSystem } = initialMode(jar.get(THEME_COOKIE)?.value, sent.get(COLOR_SCHEME_HINT));
  return (
    <GuestProvider
      slug={slug}
      lang={lang}
      initialMenu={load.menu}
      initialStatus={status}
      initialTab={tab}
      initialMode={mode}
      followSystem={followSystem}
    >
      {children}
    </GuestProvider>
  );
}
