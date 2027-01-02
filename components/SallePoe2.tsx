import Link from "next/link";
import { notFound } from "next/navigation";
import { tousLesJeux } from "@/modules/veille";
import { Ariane } from "@/components/Ariane";
import { CarteArticle } from "@/components/Articles";
import { CampagnePoe2 } from "@/components/CampagnePoe2";
import { JsonLd } from "@/components/JsonLd";
import { BOSS_POE2, BUILD_POE2, EPISODES_POE2, SOURCES_POE2, VERSION_POE2, lienPassage, type BossPoe2 } from "@/content/poe2";
import { articlesDe } from "@/lib/jeux";
import { SITE } from "@/lib/site";

type Langue = "fr" | "en";
const base = (l: Langue) => (l === "en" ? "/en/games/path-of-exile-2/" : "/jeux/path-of-exile-2/");
export const pageBoss = (slug: string, l: Langue) => `${base(l)}${l === "en" ? "bosses" : "boss"}/${slug}/`;
const jeuxDe = (l: Langue) => (l === "en" ? { nom: "Games", href: "/en/games/" } : { nom: "Les jeux", href: "/jeux/" });

const TXT = {
  fr: {
    chapo: "Une campagne jouée pour de vrai, avec l'Ombre, sans cacher les morts. Chaque boss rencontré a sa fiche.",
    suivre: "Suivre la campagne", dernier: "Voir le dernier épisode", acte: "Acte 1, à cocher", acteTexte: "Dans l'ordre de la route. Les étapes facultatives rapportent presque toutes un bonus définitif : elles valent le détour.",
    noms: "Les noms des boss et des zones restent en anglais, comme dans les vidéos.",
    boss: "Les boss de l'acte 1", bossTexte: "Ce qui vous tue, comment l'éviter, et l'instant exact de la vidéo où Jobwow y passe.",
    obligatoire: "Sur la route", facultatif: "Facultatif", videos: "Journal vidéo", videosTexte: "Les épisodes sont en anglais et se regardent sur YouTube.", episode: "Épisode",
    build: "Le build de la campagne", buildTexte: "Jobwow suit le guide de", buildSuite: "Ce n'est pas le nôtre : tout le mérite revient à son auteur.", ouvrir: "Lire le guide sur Mobalytics",
    actus: "Actualités de Path of Exile 2", alt: "Illustration officielle de Path of Exile 2 : un guerrier casqué brandit une masse géante", version: "Version",
  },
  en: {
    chapo: "A campaign played for real, as a Shadow, with no death swept under the rug. Every boss we meet gets its page.",
    suivre: "Follow the campaign", dernier: "Watch the latest episode", acte: "Act 1, ticked off", acteTexte: "In route order. Nearly all the optional steps give a permanent bonus: they are worth the detour.",
    noms: "",
    boss: "Act 1 bosses", bossTexte: "What kills you, how to avoid it, and the exact moment in the video where Jobwow faces it.",
    obligatoire: "On the route", facultatif: "Optional", videos: "Video journal", videosTexte: "Episodes play on YouTube.", episode: "Episode",
    build: "The campaign build", buildTexte: "Jobwow follows the guide", buildSuite: "It isn't ours: all credit goes to its author.", ouvrir: "Read the guide on Mobalytics",
    actus: "Path of Exile 2 news", alt: "Official Path of Exile 2 artwork: a helmeted warrior raising a giant mace", version: "Version",
  },
} as const;

/** La salle écrite dans le code suit quand même l'état choisi dans /admin/jeux : cachée ou seulement annoncée, elle est fermée. */
async function exigerOuverte() {
  const jeu = (await tousLesJeux()).find((j) => j.slug === "path-of-exile-2");
  if (jeu?.etat !== "ouvert") notFound();
}

export async function SallePoe2({ langue = "fr" }: { langue?: Langue }) {
  await exigerOuverte();
  const t = TXT[langue];
  const articles = await articlesDe(langue, { jeu: "path-of-exile-2", limite: 3 });
  const dernier = EPISODES_POE2[EPISODES_POE2.length - 1];
  return (
    <div className="salle salle-poe2">
      <section className="salle-heros">
        {/* eslint-disable-next-line @next/next/no-img-element */}
        <img src="/images/jeux/path-of-exile-2-guerrier.jpg" alt={t.alt} style={{ objectPosition: "50% 10%" }} fetchPriority="high" />
        <div>
          <Ariane langue={langue} etapes={[jeuxDe(langue), { nom: "Path of Exile 2" }]} />
          <h1>Path of Exile 2</h1>
          <p>{t.chapo}</p>
          <div className="boutons" style={{ justifyContent: "flex-start" }}>
            <a href="#campagne" className="btn btn-or" data-cta="poe2-campagne">{t.suivre}</a>
            <a href={`https://www.youtube.com/watch?v=${dernier.id}`} rel="noopener noreferrer" className="btn btn-contour" data-cta="poe2-dernier-episode">{t.dernier}</a>
          </div>
        </div>
        <span className="salle-credit">© Grinding Gear Games</span>
      </section>

      <section id="campagne" className="salle-section" aria-labelledby="t-campagne">
        <div className="salle-deux">
          <div>
            <h2 id="t-campagne" className="salle-titre">{t.acte}</h2>
            <p>{t.acteTexte} <span className="doux">{t.noms}</span></p>
            <CampagnePoe2 langue={langue} />
          </div>
          <aside className="une-fiche">
            {/* eslint-disable-next-line @next/next/no-img-element */}
            <img src="/images/jeux/path-of-exile-2-boss.jpg" alt="" loading="lazy" />
            <div>
              <h3>{t.build}</h3>
              <p>{t.buildTexte} « {BUILD_POE2.nom} », {langue === "en" ? "by" : "de"} {BUILD_POE2.auteur}. {t.buildSuite}</p>
              <a href={BUILD_POE2.lien} rel="noopener noreferrer" className="btn btn-contour" data-cta="poe2-build">{t.ouvrir}</a>
            </div>
          </aside>
        </div>
      </section>

      <section id="boss" className="salle-section" aria-labelledby="t-boss">
        <h2 id="t-boss" className="salle-titre">{t.boss}</h2>
        <p style={{ margin: 0 }}>{t.bossTexte}</p>
        <div className="grille-boss">
          {BOSS_POE2.map((b) => (
            <Link key={b.slug} href={pageBoss(b.slug, langue)}>
              <strong>{b.nom}</strong>
              <small>{b.zone}, {(b.obligatoire ? t.obligatoire : t.facultatif).toLowerCase()}</small>
              <span>{b.essentiel[langue]}</span>
            </Link>
          ))}
        </div>
      </section>

      <section id="videos" className="salle-section" aria-labelledby="t-videos">
        <h2 id="t-videos" className="salle-titre">{t.videos}</h2>
        <p style={{ margin: 0 }}>{t.videosTexte}</p>
        <div className="episodes">
          {EPISODES_POE2.map((e) => (
            <a key={e.id} href={`https://www.youtube.com/watch?v=${e.id}`} rel="noopener noreferrer" data-cta={`poe2-episode-${e.numero}`}>
              {/* eslint-disable-next-line @next/next/no-img-element */}
              <img src={e.image} alt="" loading="lazy" />
              <strong lang="en">{e.numero}. {e.titre}</strong>
              <span>{e.resume[langue]}</span>
            </a>
          ))}
        </div>
      </section>

      {articles.length ? (
        <section className="salle-section" aria-labelledby="t-actus-poe2">
          <h2 id="t-actus-poe2" className="salle-titre">{t.actus}</h2>
          <div className="une">{articles.map((a) => <CarteArticle key={a.id} article={a} langue={langue} />)}</div>
        </section>
      ) : null}
      <div style={{ height: 72 }} />
    </div>
  );
}

const FICHE = {
  fr: { fiche: "Fiche de boss", zone: "Zone", route: "Sur la route", oui: "Oui, il bloque l'acte", non: "Non, facultatif", degats: "Dégâts", recompense: "Récompense", tue: "Ce qui vous tue, et la parade", video: "Dans la vidéo de Jobwow", voir: "Voir le passage", autres: "Les autres boss de l'acte 1", tous: "Revenir à la salle", methode: "Fiche rédigée d'après la vidéo de Jobwow, pour la version" },
  en: { fiche: "Boss page", zone: "Zone", route: "On the route", oui: "Yes, it gates the act", non: "No, optional", degats: "Damage", recompense: "Reward", tue: "What kills you, and the answer", video: "In Jobwow's video", voir: "Watch this fight", autres: "The other Act 1 bosses", tous: "Back to the room", methode: "Written from Jobwow's video, for version" },
} as const;

export async function FicheBossPoe2({ boss: b, langue = "fr" }: { boss: BossPoe2; langue?: Langue }) {
  await exigerOuverte();
  const t = FICHE[langue];
  const ep = EPISODES_POE2[b.video.episode - 1];
  const rang = BOSS_POE2.indexOf(b);
  const voisins = [BOSS_POE2[rang - 1], BOSS_POE2[rang + 1]].filter(Boolean);
  return (
    <div className="salle salle-poe2">
      <JsonLd donnees={{ "@context": "https://schema.org", "@type": "Article", headline: `${b.nom}, Path of Exile 2`, description: b.essentiel[langue], inLanguage: langue === "en" ? "en" : "fr-FR", url: `${SITE.url}${pageBoss(b.slug, langue)}`, image: `${SITE.url}${ep.image}`, author: { "@type": "Person", name: SITE.auteur }, publisher: { "@id": `${SITE.url}/#organisation` } }} />
      <section className="salle-section" style={{ paddingTop: 40 }}>
        <Ariane langue={langue} etapes={[jeuxDe(langue), { nom: "Path of Exile 2", href: base(langue) }, { nom: b.nom }]} />
        <h1 className="salle-titre" style={{ fontSize: "clamp(32px, 4vw, 52px)", lineHeight: 1.08, margin: "10px 0 28px" }}>{b.nom}</h1>
        <div className="salle-deux">
          <div>
            <p className="essentiel">{b.essentiel[langue]}</p>
            <h2 style={{ margin: "36px 0 0", fontSize: 24 }}>{t.tue}</h2>
            <dl className="dangers">
              {b.dangers.map((d) => <div key={d.attaque.fr}><dt>{d.attaque[langue]}</dt><dd>{d.parade[langue]}</dd></div>)}
            </dl>
          </div>
          <aside className="une-fiche">
            <a href={lienPassage(b)} rel="noopener noreferrer" tabIndex={-1} aria-hidden="true">
              {/* eslint-disable-next-line @next/next/no-img-element */}
              <img src={ep.image} alt="" />
            </a>
            <div>
              <h2>{t.video}</h2>
              <p>{b.chezJobwow[langue]}</p>
              <a href={lienPassage(b)} rel="noopener noreferrer" className="btn btn-or" data-cta={`boss-video-${b.slug}`}>{t.voir} ({b.video.debut})</a>
              <dl className="fiche-faits" style={{ marginTop: 26 }}>
                <dt>{t.zone}</dt><dd>{b.zone}</dd>
                <dt>{t.route}</dt><dd>{b.obligatoire ? t.oui : t.non}</dd>
                <dt>{t.degats}</dt><dd>{b.degats[langue]}</dd>
                {b.recompense ? <><dt>{t.recompense}</dt><dd>{b.recompense[langue]}</dd></> : null}
              </dl>
            </div>
          </aside>
        </div>
        <p className="doux" style={{ fontSize: 16, marginTop: 28 }}>{t.methode} {VERSION_POE2}. {langue === "en" ? "Cross-checked with" : "Recoupée avec"}{" "}
          {SOURCES_POE2.map((s, i) => <span key={s.nom}>{i ? ", " : ""}<a href={s.lien} rel="noopener noreferrer">{s.nom}</a></span>)}.</p>
      </section>
      <section className="salle-section" aria-labelledby="t-autres">
        <h2 id="t-autres" className="salle-titre" style={{ fontSize: 26 }}>{t.autres}</h2>
        <div className="grille-boss">
          {voisins.map((v) => <Link key={v.slug} href={pageBoss(v.slug, langue)}><strong>{v.nom}</strong><small>{v.zone}</small></Link>)}
          <Link href={`${base(langue)}#boss`}><strong>{t.tous}</strong><small>Path of Exile 2</small></Link>
        </div>
      </section>
    </div>
  );
}
