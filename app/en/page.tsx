import type { Metadata } from "next";
import { Portail } from "@/components/Portail";
import { SITE } from "@/lib/site";

export const dynamic = "force-dynamic";

const DESCRIPTION =
  "Jobwow's multi-game site: WoW Forever from 1 to 60 quest by quest, the Path of Exile 2 campaign boss by boss, videos and news.";

export const metadata: Metadata = {
  title: { absolute: `${SITE.nom}: WoW Forever and Path of Exile 2 guides` },
  description: DESCRIPTION,
  alternates: { canonical: "/en/", languages: { fr: "/", en: "/en/", "x-default": "/" } },
};

export default function AccueilAnglais() {
  return <Portail langue="en" description={DESCRIPTION} />;
}
