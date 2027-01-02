import type { Metadata } from "next";
import { SallePoe2 } from "@/components/SallePoe2";
import { languesDe } from "@/lib/anglais";

export const dynamic = "force-dynamic";

const DESCRIPTION = "La campagne de Path of Exile 2 boss par boss : ce qui tue dans l'acte 1, comment l'éviter, une liste à cocher et le journal vidéo de Jobwow.";

export const metadata: Metadata = {
  title: "Path of Exile 2 en français : campagne, boss de l'acte 1 et vidéos",
  description: DESCRIPTION,
  alternates: { canonical: "/jeux/path-of-exile-2/", languages: languesDe("/jeux/path-of-exile-2/") },
  openGraph: { title: "Path of Exile 2, la campagne de Jobwow", description: DESCRIPTION, images: [{ url: "/images/jeux/path-of-exile-2-boss.jpg", width: 1120, height: 640, alt: "Path of Exile 2, © Grinding Gear Games" }] },
};

export default function Page() {
  return <SallePoe2 />;
}
