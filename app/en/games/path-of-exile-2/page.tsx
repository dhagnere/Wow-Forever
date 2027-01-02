import type { Metadata } from "next";
import { SallePoe2 } from "@/components/SallePoe2";
import { languesDe } from "@/lib/anglais";

export const dynamic = "force-dynamic";

const DESCRIPTION = "The Path of Exile 2 campaign boss by boss: what kills you in Act 1, how to avoid it, a checklist to tick and Jobwow's video journal.";

export const metadata: Metadata = {
  title: "Path of Exile 2: campaign, Act 1 bosses and videos",
  description: DESCRIPTION,
  alternates: { canonical: "/en/games/path-of-exile-2/", languages: languesDe("/jeux/path-of-exile-2/") },
  openGraph: { title: "Path of Exile 2, Jobwow's campaign", description: DESCRIPTION, images: [{ url: "/images/jeux/path-of-exile-2-boss.jpg", width: 1120, height: 640, alt: "Path of Exile 2, © Grinding Gear Games" }] },
};

export default function Page() {
  return <SallePoe2 langue="en" />;
}
