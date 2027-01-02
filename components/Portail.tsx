import Link from "next/link";
import { guidesDuJoueur, jeuxVisibles, videosChaine } from "@/modules/veille";
import { Portes } from "@/components/Jeux";
import { FilTaverne } from "@/components/FilTaverne";
import { JsonLd } from "@/components/JsonLd";
import { FormulaireLettre } from "@/app/(site)/lettre/FormulaireLettre";
import { articlesDe, composerFil } from "@/lib/jeux";
import { joueurConnecte } from "@/lib/joueur";
import { decrireProgression, type Reprise } from "@/lib/progression";
import { donneesOrganisation } from "@/lib/referencement";
import { SITE } from "@/lib/site";

const TXT = {
  fr: {
    titre: ["Chaque jeu a sa porte.", "On les pousse toutes."],
    chapo: "Guides en français, journal de campagne en vidéo et actualité triée. Jobwow joue, tombe, recommence, et vous raconte.",
    reprendre: "Reprendre où vous en étiez",
    sansCompte: "Un compte gratuit garde votre progression dans chaque jeu, sur tous vos appareils.",
    sansProgression: "Rien de coché pour l'instant. Choisissez une porte et commencez.",
    compte: "Créer mon compte", actus: "Toutes les actualités", videos: "Toutes les vidéos",
    comptoir: "Le Comptoir", monde: "Trouver du monde", mondeTexte: "Les guildes francophones de WoW Forever posent leur annonce ici. Lisez-les, ou ajoutez la vôtre.", guildes: "Voir le tableau",
    porte: "Choisir la prochaine porte", voteTexte: "Un vote par compte. Le jeu en tête a le plus de chances d'ouvrir ensuite.", voter: "Voter",
    proposerTexte: "Un jeu vous manque ? Dites lequel, et pourquoi il mérite une salle.", proposer: "Proposer un jeu",
    lettre: "La Lettre du dimanche", lettreTexte: "À 10 h : le billet de Jobwow et les nouvelles de la semaine. Désinscription en un clic.",
    epave: "Une épave au soleil couchant, capture de Jobwow dans WoW Forever",
  },
  en: {
    titre: ["Every game has its door.", "We push them all."],
    chapo: "Guides, a campaign journal on video and sorted news. Jobwow plays, dies, tries again, and tells you about it.",
    reprendre: "Pick up where you left off",
    sansCompte: "A free account keeps your progress in every game, on all your devices.",
    sansProgression: "Nothing ticked yet. Pick a door and get started.",
    compte: "Create my account", actus: "All the news", videos: "All the videos",
    comptoir: "The Bar", monde: "Find people to play with", mondeTexte: "French-speaking WoW Forever guilds post their notices here. Read them, or add yours.", guildes: "See the board",
    porte: "Choose the next door", voteTexte: "One vote per account. The leading game has the best chance of opening next.", voter: "Vote",
    proposerTexte: "Missing a game? Tell us which one, and why it deserves a room.", proposer: "Suggest a game",
    lettre: "The Sunday newsletter", lettreTexte: "At 10 am (Paris time): Jobwow's note and the week's news. One-click unsubscribe.",
    epave: "A wreck at sunset, Jobwow's screenshot from WoW Forever",
  },
} as const;

/** La dernière progression de chaque jeu, la plus récente d'abord. */
async function reprises(langue: "fr" | "en"): Promise<Reprise[] | null> {
  const j = await joueurConnecte();
  if (!j) return null;
  const vues = new Map<string, Reprise>();
  for (const g of (await guidesDuJoueur(j.id).catch(() => [])).filter((x) => x.faites > 0)) {
    const r = decrireProgression(g.guide, g.faites, langue);
    if (!vues.has(r.jeu)) vues.set(r.jeu, r);
  }
  return [...vues.values()];
}

/** Accueil de la Taverne (/ et /en/) : les portes des jeux, la reprise, le fil de tous les jeux, le Comptoir. */
export async function Portail({ langue = "fr", description }: { langue?: "fr" | "en"; description: string }) {
  const t = TXT[langue];
  const en = langue === "en";
  const [jeux, articles, videos, suite] = await Promise.all([
    jeuxVisibles(), articlesDe(langue, { limite: 12 }), videosChaine(SITE.youtubeChaine), reprises(langue),
  ]);
  const vote = jeux.some((j) => j.etat === "annonce");
  const racine = en ? `${SITE.url}/en/` : `${SITE.url}/`;
  const lien = (fr: string, anglais: string) => (en ? anglais : fr);
  return (
    <>
      <JsonLd
        donnees={{
          "@context": "https://schema.org",
          "@graph": [
            donneesOrganisation(),
            {
              "@type": "WebSite", "@id": `${racine}#site`, name: SITE.nom, url: racine, inLanguage: en ? "en" : "fr-FR", description,
              publisher: { "@id": `${SITE.url}/#organisation` },
              potentialAction: { "@type": "SearchAction", target: `${SITE.url}${lien("/recherche/", "/en/search/")}?q={search_term_string}`, "query-input": "required name=search_term_string" },
            },
          ],
        }}
      />
      <section className="portail-tete">
        <h1>{t.titre[0]} <span>{t.titre[1]}</span></h1>
        <p>{t.chapo}</p>
      </section>
      <Portes jeux={jeux} langue={langue} />

      <section className="reprendre" aria-labelledby="t-reprendre">
        <div>
          <h2 id="t-reprendre">{t.reprendre}</h2>
          {suite?.length ? suite.map((r) => (
            <Link key={r.lien} href={r.lien} className="reprise" style={{ ["--jeu" as string]: jeux.find((j) => j.slug === r.jeu)?.couleur }} data-cta={`reprendre-${r.jeu}`}>
              <strong>{r.nom}</strong>, {r.bilan}
              {r.part !== null ? <span className="jauge" aria-hidden="true"><span style={{ width: `${r.part}%` }} /></span> : null}
            </Link>
          )) : (
            <>
              <p>{suite ? t.sansProgression : t.sansCompte}</p>
              {suite ? null : <Link href={lien("/compte/", "/en/account/")} className="btn btn-contour" data-cta="compte-accueil">{t.compte}</Link>}
            </>
          )}
        </div>
      </section>

      <section className="fil-taverne" aria-labelledby="t-fil">
        <FilTaverne nouvelles={composerFil(articles, videos.slice(0, 12), jeux, langue)} langue={langue} />
        <p className="fil-suite">
          <Link href={lien("/actualites/", "/en/news/")} className="lien-suite">{t.actus}</Link>
          <Link href={lien("/carnet/videos/", "/en/notebook/videos/")} className="lien-suite">{t.videos}</Link>
        </p>
      </section>

      <section className="comptoir" aria-labelledby="t-comptoir">
        {/* eslint-disable-next-line @next/next/no-img-element */}
        <img src="/images/heros-accueil-1920.jpg" srcSet="/images/heros-accueil-960.jpg 960w, /images/heros-accueil-1920.jpg 1920w" sizes="100vw" alt={t.epave} loading="lazy" />
        <div>
          <h2 id="t-comptoir">{t.comptoir}</h2>
          <div className="comptoir-grille">
            <div>
              <h3>{t.monde}</h3>
              <p>{t.mondeTexte}</p>
              <Link href={lien("/guildes/", "/en/guilds/")} className="porte-bouton" data-cta="guildes-accueil">{t.guildes}</Link>
            </div>
            <div>
              <h3>{t.porte}</h3>
              <p>{vote ? t.voteTexte : t.proposerTexte}</p>
              <Link href={vote ? lien("/jeux/#vote", "/en/games/#vote") : lien("/contact/", "/en/contact/")} className="porte-bouton" data-cta="prochaine-porte">{vote ? t.voter : t.proposer}</Link>
            </div>
            <div>
              <h3>{t.lettre}</h3>
              <p>{t.lettreTexte}</p>
              <FormulaireLettre langue={langue} cta={`lettre-accueil-form${en ? "-en" : ""}`} />
            </div>
          </div>
        </div>
      </section>
    </>
  );
}
