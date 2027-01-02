import type { Metadata } from "next";
import { ListeJeux } from "@/components/ListeJeux";
import { languesDe } from "@/lib/anglais";

export const dynamic = "force-dynamic";

export const metadata: Metadata = {
  title: "Les jeux de la Taverne",
  description: "WoW Forever, Path of Exile 2 et les jeux à venir : choisissez une porte, ou votez pour la prochaine.",
  alternates: { canonical: "/jeux/", languages: languesDe("/jeux/") },
};

export default async function Jeux({ searchParams }: { searchParams: Promise<{ vote?: string | string[] }> }) {
  const { vote } = await searchParams;
  return <ListeJeux vote={typeof vote === "string" ? vote : undefined} />;
}
