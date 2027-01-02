import { notFound } from "next/navigation";
import { jeuDeVideo, jeuxVisibles, videosChaine } from "@/modules/veille";
import { Ariane } from "@/components/Ariane";
import { CarteArticle } from "@/components/Articles";
import { LienJeu } from "@/components/Jeux";
import { articlesDe } from "@/lib/jeux";
import { miniatureDe, titreAffichable } from "@/lib/miniatureVideo";
import { SITE } from "@/lib/site";

/** Salle d'un jeu ajouté depuis /admin/jeux : image, rubriques, vidéos et articles rangés sous ce jeu. Aucune ligne de code à écrire. */
export async function SalleJeu({ slug, langue = "fr" }: { slug: string; langue?: "fr" | "en" }) {
  const en = langue === "en";
  const jeux = await jeuxVisibles();
  const jeu = jeux.find((j) => j.slug === slug && j.etat === "ouvert");
  if (!jeu) notFound();
  const [articles, chaine] = await Promise.all([articlesDe(langue, { jeu: slug, limite: 6 }), videosChaine(SITE.youtubeChaine)]);
  const videos = chaine.filter((v) => jeuDeVideo(v.titre, jeux)?.slug === slug).slice(0, 6);
  return (
    <div className="salle" style={{ ["--jeu" as string]: jeu.couleur }}>
      <section className="salle-heros">
        {/* eslint-disable-next-line @next/next/no-img-element */}
        <img src={jeu.image} alt={jeu.imageAlt} style={{ objectPosition: jeu.cadrage }} fetchPriority="high" />
        <div>
          <Ariane langue={langue} etapes={[en ? { nom: "Games", href: "/en/games/" } : { nom: "Les jeux", href: "/jeux/" }, { nom: jeu.nom }]} />
          <h1>{jeu.nom}</h1>
          <p>{en ? jeu.accrocheEn || jeu.accroche : jeu.accroche}</p>
        </div>
        <span className="salle-credit">{jeu.credit}</span>
      </section>
      {jeu.rubriques.length ? (
        <section className="salle-section" aria-labelledby="t-rubriques">
          <h2 id="t-rubriques" className="salle-titre">{en ? "Start here" : "Par où commencer"}</h2>
          <div className="rubriques-jeu">
            {jeu.rubriques.map((r) => <LienJeu key={r.lien} href={r.lien} langue={langue} cta={`salle-${slug}`}><strong>{r.titre}</strong>{r.texte}</LienJeu>)}
          </div>
        </section>
      ) : null}
      {videos.length ? (
        <section id="videos" className="salle-section" aria-labelledby="t-videos">
          <h2 id="t-videos" className="salle-titre">{en ? "Videos" : "Vidéos"}</h2>
          <div className="episodes">
            {videos.map((v) => (
              <a key={v.id} href={v.lien} rel="noopener noreferrer" data-cta={`salle-video-${slug}`}>
                {/* eslint-disable-next-line @next/next/no-img-element */}
                <img src={miniatureDe(v)} alt="" loading="lazy" />
                <strong>{titreAffichable(v.titre)}</strong>
              </a>
            ))}
          </div>
        </section>
      ) : null}
      {articles.length ? (
        <section className="salle-section" aria-labelledby="t-articles">
          <h2 id="t-articles" className="salle-titre">Articles</h2>
          <div className="une">{articles.map((a) => <CarteArticle key={a.id} article={a} langue={langue} />)}</div>
        </section>
      ) : null}
      {!jeu.rubriques.length && !videos.length && !articles.length ? (
        <section className="salle-section"><p>{en ? "The room has just opened. The first guides and videos will land here." : "La salle vient d'ouvrir. Les premiers guides et les premières vidéos arriveront ici."}</p></section>
      ) : null}
      <div style={{ height: 72 }} />
    </div>
  );
}
