import { GuestProvider } from "@/components/guest-provider";
import { QrError } from "@/components/entry-screens";
import { cookies } from "next/headers";
import { loadTable, loadTableState, pageLang } from "@/lib/server/page";
import { THEME_COOKIE, parseMode } from "@/lib/theme";

export default async function TableLayout({ children, params }: LayoutProps<"/t/[slug]">) {
  const { slug } = await params;
  const [load, chosen] = await Promise.all([loadTable(slug), pageLang()]);
  const lang = chosen ?? "en";
  if (load.kind !== "ok") return <QrError lang={lang} rateLimited={load.kind === "rate_limited"} maintenance={load.kind === "maintenance"} />;
  const { status, tab } = await loadTableState(slug);
  const mode = parseMode((await cookies()).get(THEME_COOKIE)?.value);
  return (
    <GuestProvider slug={slug} lang={lang} initialMenu={load.menu} initialStatus={status} initialTab={tab} initialMode={mode}>
      {children}
    </GuestProvider>
  );
}
