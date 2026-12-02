import type { Metadata } from "next";
import { ContactScreen } from "@/components/contact-screen";
import { loadTable } from "@/lib/server/page";

export async function generateMetadata({ params }: PageProps<"/t/[slug]/contact">): Promise<Metadata> {
  const load = await loadTable((await params).slug);
  return { title: load.kind === "ok" ? load.menu.cafe.name || "Tawla" : "Tawla" };
}

export default function ContactPage() {
  return <ContactScreen />;
}
