import type { Metadata } from "next";
import { Portail } from "@/components/Portail";
import { IMAGE_PARTAGE } from "@/lib/referencement";
import { SITE } from "@/lib/site";

export const dynamic = "force-dynamic";

const DESCRIPTION =
  "Le site multi-jeux de Jobwow, en français : WoW Forever de 1 à 60 quête par quête, la campagne de Path of Exile 2 boss par boss, des vidéos et l'actualité.";

export const metadata: Metadata = {
  title: { absolute: `${SITE.nom} : WoW Forever et Path of Exile 2 en français` },
  description: DESCRIPTION,
  alternates: { canonical: "/", languages: { fr: "/", en: "/en/", "x-default": "/" } },
  openGraph: { siteName: SITE.nom, locale: "fr_FR", type: "website", title: "Chaque jeu a sa porte. On les pousse toutes.", description: DESCRIPTION, url: "/", images: [IMAGE_PARTAGE] },
};

export default function Accueil() {
  return <Portail description={DESCRIPTION} />;
}
