import type { Metadata } from "next";
import { CadreEn } from "@/components/CadreEn";
import { Mesure } from "@/components/Mesure";
import { MesureAudience } from "@/components/MesureAudience";
import { BandeauCookies } from "@/components/BandeauCookies";
import { SITE } from "@/lib/site";
import { IMAGE_PARTAGE } from "@/lib/referencement";

export const metadata: Metadata = {
  title: { default: `${SITE.nom}: guides, bosses and a video journal, one game at a time`, template: `%s · ${SITE.nom}` },
  description: "Jobwow's multi-game site: WoW Forever from 1 to 60 quest by quest, the Path of Exile 2 campaign boss by boss, videos and news.",
  openGraph: { siteName: SITE.nom, locale: "en_GB", type: "website", images: [{ ...IMAGE_PARTAGE, alt: "La Taverne Éternelle, Jobwow's gaming site" }] },
};

export default function LayoutAnglais({ children }: { children: React.ReactNode }) {
  return (
    <>
      <CadreEn>{children}</CadreEn>
      <Mesure />
      {SITE.gtmId ? (
        <>
          <MesureAudience gtmId={SITE.gtmId} />
          <BandeauCookies langue="en" />
        </>
      ) : null}
    </>
  );
}
