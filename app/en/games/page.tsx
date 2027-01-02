import type { Metadata } from "next";
import { ListeJeux } from "@/components/ListeJeux";
import { languesDe } from "@/lib/anglais";

export const dynamic = "force-dynamic";

export const metadata: Metadata = {
  title: "The Tavern's games",
  description: "WoW Forever, Path of Exile 2 and the games still to come: pick a door, or vote for the next one.",
  alternates: { canonical: "/en/games/", languages: languesDe("/jeux/") },
};

export default async function Jeux({ searchParams }: { searchParams: Promise<{ vote?: string | string[] }> }) {
  const { vote } = await searchParams;
  return <ListeJeux langue="en" vote={typeof vote === "string" ? vote : undefined} />;
}
