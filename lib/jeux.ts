import { listerPublies, listerPubliesEn, jeuDeVideo, type Article, type VideoChaine } from "@/modules/veille";
import type { Jeu } from "@/config/jeux";
import { EPISODES_POE2 } from "@/content/poe2";
import type { Nouvelle } from "@/components/FilTaverne";
import { ecranArticle } from "@/lib/ecrans";
import { miniatureDe, titreAffichable } from "@/lib/miniatureVideo";
import { dateCourte } from "@/lib/site";

type Langue = "fr" | "en";
const dateEn = (d: Date) => new Intl.DateTimeFormat("en-GB", { day: "numeric", month: "short", timeZone: "Europe/Paris" }).format(d);
const dateDe = (d: Date, l: Langue) => (l === "en" ? dateEn(d) : dateCourte(d));

export const articlesDe = (langue: Langue, f: { jeu?: string; limite: number }): Promise<Article[]> =>
  (langue === "en" ? listerPubliesEn(f) : listerPublies(f)).catch(() => []);

/** Vidéos et articles de tous les jeux, du plus récent au plus ancien. Un même jeu ne remplit jamais tout le fil. */
export function composerFil(articles: Article[], videos: VideoChaine[], jeux: Jeu[], langue: Langue): Nouvelle[] {
  const court = (j: Jeu | null | undefined) => (j ? { slug: j.slug, nom: j.nom, couleur: j.couleur } : null);
  const tous = [
    ...articles.flatMap((a) => a.publieLe ? [{
      quand: a.publieLe.getTime(), cle: `a${a.id}`, href: langue === "en" ? `/en/articles/${a.slug}/` : `/articles/${a.slug}/`, titre: a.titre,
      image: a.image ? `/medias/${a.image.id}/` : `/images/jeu/ecrans/${ecranArticle(a)}-800.jpg`,
      jeu: court(jeux.find((j) => j.slug === a.jeu)), genre: "Article", date: dateDe(a.publieLe, langue),
    }] : []),
    ...videos.map((v) => ({
      quand: v.publieLe ? new Date(v.publieLe).getTime() : 0, cle: `v${v.id}`, href: v.lien, titre: titreAffichable(v.titre), image: EPISODES_POE2.find((e) => e.id === v.id)?.image ?? miniatureDe(v),
      jeu: court(jeuDeVideo(v.titre, jeux)), genre: langue === "en" ? "Video" : "Vidéo", date: v.publieLe ? dateDe(new Date(v.publieLe), langue) : "",
    })),
  ].sort((x, y) => y.quand - x.quand);
  return tous.map(({ cle, href, titre, image, jeu, genre, date }) => ({ cle, href, titre, image, jeu, genre, date }));
}
