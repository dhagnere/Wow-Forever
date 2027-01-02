import type { Metadata } from "next";
import Link from "next/link";
import { videosChaine } from "@/modules/veille";
import { Ariane } from "@/components/Ariane";
import { VideosChaine } from "@/components/VideosChaine";
import { languesDe } from "@/lib/anglais";
import { SITE } from "@/lib/site";

// La liste suit la chaîne : relue au plus toutes les 10 minutes (« Rafraîchir » dans /admin/videos pour tout de suite).
export const revalidate = 600;

export const metadata: Metadata = {
  title: "Les vidéos de Jobwow — le Journal en images",
  description: "Les séances de jeu de Jobwow : WoW Forever de 1 à 60, la campagne de Path of Exile 2, chapitre par chapitre.",
  alternates: { canonical: "/carnet/videos/", languages: languesDe("/carnet/videos/") },
};

export default async function VideosJobwow() {
  const videos = await videosChaine(SITE.youtubeChaine);
  return (
    <>
      <section className="bandeau-page">
        <div className="wrap">
          <Ariane etapes={[{ nom: "Le Carnet de Jobwow", href: "/carnet/" }, { nom: "Les vidéos" }]} />
          <p className="surtitre">Le Journal de Jobwow en images</p>
          <h1>Les vidéos de Jobwow</h1>
          <p className="chapo">
            WoW Forever de 1 à 60, Path of Exile 2 acte par acte. Chaque vidéo a ses chapitres, pour aller droit au boss ou à la zone
            qui vous intéresse. Le récit de la semaine reste dans le <Link href="/carnet/">Carnet</Link>.
          </p>
        </div>
      </section>
      <div className="wrap contenu">
        <VideosChaine videos={videos} />
      </div>
    </>
  );
}
