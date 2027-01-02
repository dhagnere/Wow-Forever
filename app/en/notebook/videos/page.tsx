import type { Metadata } from "next";
import Link from "next/link";
import { videosChaine } from "@/modules/veille";
import { Ariane } from "@/components/Ariane";
import { VideosChaine } from "@/components/VideosChaine";
import { SITE } from "@/lib/site";

// La liste suit la chaîne : relue au plus toutes les 10 minutes (« Rafraîchir » dans /admin/videos pour tout de suite).
export const revalidate = 600;

export const metadata: Metadata = {
  title: "Jobwow's videos — the Journal on screen",
  description: "Jobwow's play sessions: WoW Forever from 1 to 60 and the Path of Exile 2 campaign, split into chapters.",
  alternates: { canonical: "/en/notebook/videos/", languages: { fr: "/carnet/videos/", en: "/en/notebook/videos/", "x-default": "/carnet/videos/" } },
};

export default async function JobwowVideos() {
  const videos = await videosChaine(SITE.youtubeChaine);
  return (
    <>
      <section className="bandeau-page">
        <div className="wrap">
          <Ariane langue="en" etapes={[{ nom: "Jobwow's Notebook", href: "/en/notebook/" }, { nom: "Videos" }]} />
          <p className="surtitre">Jobwow&apos;s Journal on screen</p>
          <h1>Jobwow&apos;s videos</h1>
          <p className="chapo">
            WoW Forever from 1 to 60, Path of Exile 2 act by act. Each video has chapters, so you can jump straight to the boss or
            zone you want. The weekly story stays in the <Link href="/en/notebook/">Notebook</Link>.
          </p>
        </div>
      </section>
      <div className="wrap contenu">
        <VideosChaine videos={videos} langue="en" />
      </div>
    </>
  );
}
